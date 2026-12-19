import VideoToolbox

protocol FrameDecoding: AnyObject, Sendable {
  // Answers once per frame, with nil for a frame that is not shown or that the decoder dropped.
  func decode(
    _ frame: CMSampleBuffer,
    shown: Bool,
    completion: @escaping @Sendable (Result<CVImageBuffer?, VideoDecoderFailure>) -> Void
  )
  func invalidate()
}

final class HardwareFrameDecoder: FrameDecoding, @unchecked Sendable {
  private let session: VTDecompressionSession

  init(format: CMFormatDescription) throws {
    if CMFormatDescriptionGetMediaSubType(format) == kCMVideoCodecType_VP9, !VideoDecoderSupport.decodesVP9 {
      throw VideoDecoderFailure.refused(kVTCouldNotFindVideoDecoderErr)
    }
    let specification = [kVTVideoDecoderSpecification_RequireHardwareAcceleratedVideoDecoder: true] as CFDictionary
    let attributes = [kCVPixelBufferIOSurfacePropertiesKey: [:] as CFDictionary] as CFDictionary
    var created: VTDecompressionSession?
    let status = VTDecompressionSessionCreate(
      allocator: kCFAllocatorDefault,
      formatDescription: format,
      decoderSpecification: specification,
      imageBufferAttributes: attributes,
      outputCallback: nil,
      decompressionSessionOut: &created
    )
    guard status == noErr, let created else { throw VideoDecoderFailure.refused(status) }
    session = created
    VTSessionSetProperty(created, key: kVTDecompressionPropertyKey_RealTime, value: kCFBooleanTrue)
  }

  func decode(
    _ frame: CMSampleBuffer,
    shown: Bool,
    completion: @escaping @Sendable (Result<CVImageBuffer?, VideoDecoderFailure>) -> Void
  ) {
    var flags: VTDecodeFrameFlags = [._EnableAsynchronousDecompression]
    if !shown { flags.insert(._DoNotOutputFrame) }
    let once = OnceFlag()
    let status = VTDecompressionSessionDecodeFrame(
      session,
      sampleBuffer: frame,
      flags: flags,
      infoFlagsOut: nil
    ) { status, _, image, _, _ in
      guard once.claim() else { return }
      completion(status == noErr ? .success(image) : .failure(Self.failure(status)))
    }
    // A refused frame may or may not have called back.
    if status != noErr, once.claim() { completion(.failure(Self.failure(status))) }
  }

  func invalidate() {
    VTDecompressionSessionInvalidate(session)
  }

  private static func failure(_ status: OSStatus) -> VideoDecoderFailure {
    status == kVTInvalidSessionErr ? .sessionLost : .broken(status)
  }
}
