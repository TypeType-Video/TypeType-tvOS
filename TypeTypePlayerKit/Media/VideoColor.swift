import CoreMedia

// ISO/IEC 23091 numbers, as containers carry them.
public struct VideoColor: Equatable, Sendable {
  public let primaries: Int
  public let transfer: Int
  public let matrix: Int
  public let isFullRange: Bool
  public let bitDepth: Int
  public let masteringDisplay: Data?
  public let contentLight: Data?

  public var isHDR: Bool { transfer == 16 || transfer == 18 }

  var formatExtensions: [CFString: Any] {
    var result: [CFString: Any] = [
      kCMFormatDescriptionExtension_FullRangeVideo: isFullRange,
      kCMFormatDescriptionExtension_BitsPerComponent: bitDepth,
    ]
    result[kCMFormatDescriptionExtension_ColorPrimaries] =
      CVColorPrimariesGetStringForIntegerCodePoint(Int32(primaries))?.takeUnretainedValue()
    result[kCMFormatDescriptionExtension_TransferFunction] =
      CVTransferFunctionGetStringForIntegerCodePoint(Int32(transfer))?.takeUnretainedValue()
    result[kCMFormatDescriptionExtension_YCbCrMatrix] =
      CVYCbCrMatrixGetStringForIntegerCodePoint(Int32(matrix))?.takeUnretainedValue()
    result[kCMFormatDescriptionExtension_MasteringDisplayColorVolume] = masteringDisplay
    result[kCMFormatDescriptionExtension_ContentLightLevelInfo] = contentLight
    return result
  }

  // The decoder hands pictures over without the luminance of the stream, and the display then guesses its tone
  // mapping.
  func mark(_ image: CVImageBuffer) {
    var marks: [CFString: Any] = [:]
    marks[kCVImageBufferColorPrimariesKey] = CVColorPrimariesGetStringForIntegerCodePoint(Int32(primaries))?.takeUnretainedValue()
    marks[kCVImageBufferTransferFunctionKey] = CVTransferFunctionGetStringForIntegerCodePoint(Int32(transfer))?.takeUnretainedValue()
    marks[kCVImageBufferYCbCrMatrixKey] = CVYCbCrMatrixGetStringForIntegerCodePoint(Int32(matrix))?.takeUnretainedValue()
    marks[kCVImageBufferMasteringDisplayColorVolumeKey] = masteringDisplay
    marks[kCVImageBufferContentLightLevelInfoKey] = contentLight
    CVBufferSetAttachments(image, marks as CFDictionary, .shouldPropagate)
  }
}
