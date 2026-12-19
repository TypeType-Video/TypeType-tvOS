import Foundation

struct VP9Configuration {
  var profile: UInt8 = 0
  var level: UInt8
  var bitDepth: UInt8 = 8
  var chroma: UInt8 = 1
  var primaries: UInt8 = 1
  var transfer: UInt8 = 1
  var matrix: UInt8 = 1
  var isFullRange = false

  // `features` is the optional WebM private data: pairs of identifier, length 1 and value.
  init(features: Data?, colour: WebMColour?, width: Int, height: Int) {
    level = Self.level(width: width, height: height)
    var values: [UInt8: UInt8] = [:]
    var bytes = features.map(Array.init) ?? []
    while bytes.count >= 3, bytes[1] == 1 {
      values[bytes[0]] = bytes[2]
      bytes.removeFirst(3)
    }
    if let colour {
      if colour.bitsPerChannel > 8 { bitDepth = UInt8(clamping: colour.bitsPerChannel) }
      primaries = Self.known(colour.primaries)
      transfer = Self.known(colour.transfer)
      matrix = Self.known(colour.matrix)
      isFullRange = colour.isFullRange
    }
    if let value = values[3], value >= 8 { bitDepth = value }
    profile = values[1] ?? (bitDepth > 8 ? 2 : 0)
    if let value = values[2], value > 0 { level = value }
    if let value = values[4] { chroma = value }
  }

  var record: Data {
    Data([1, 0, 0, 0, profile, level, bitDepth << 4 | (chroma & 7) << 1 | (isFullRange ? 1 : 0),
          primaries, transfer, matrix, 0, 0])
  }

  func color(mastering: Data?, light: Data?) -> VideoColor {
    VideoColor(
      primaries: Int(primaries),
      transfer: Int(transfer),
      matrix: Int(matrix),
      isFullRange: isFullRange,
      bitDepth: Int(bitDepth),
      masteringDisplay: mastering,
      contentLight: light
    )
  }

  private static func known(_ value: Int) -> UInt8 {
    value == 0 || value == 2 ? 1 : UInt8(clamping: value)
  }

  private static func level(width: Int, height: Int) -> UInt8 {
    let levels: [(size: Int, level: UInt8)] = [
      (122_880, 20), (245_760, 21), (552_960, 30), (983_040, 31), (2_228_224, 41), (8_912_896, 51),
    ]
    return levels.first { width * height <= $0.size }?.level ?? 61
  }
}
