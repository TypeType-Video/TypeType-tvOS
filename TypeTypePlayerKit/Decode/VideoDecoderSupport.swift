import VideoToolbox

public enum VideoDecoderSupport {
  // Once per process: the registration has to come before the question.
  public static let decodesVP9: Bool = {
    // The call exists from the 26.2 SDKs on, which no compilation condition can ask for directly.
#if compiler(>=6.2.3)
    if #available(iOS 26.2, tvOS 26.2, *) {
      VTRegisterSupplementalVideoDecoderIfAvailable(kCMVideoCodecType_VP9)
    }
#endif
    return VTIsHardwareDecodeSupported(kCMVideoCodecType_VP9)
  }()

  // Codecs the display layer does not take compressed.
  static func needsDecoder(_ format: CMFormatDescription) -> Bool {
    CMFormatDescriptionGetMediaSubType(format) == kCMVideoCodecType_VP9
  }
}

public enum VideoDecoderFailure: Error, Equatable, Sendable {
  case refused(OSStatus)
  case broken(OSStatus)
  case tooSlow(dropped: Int, of: Int)
  case sessionLost
}
