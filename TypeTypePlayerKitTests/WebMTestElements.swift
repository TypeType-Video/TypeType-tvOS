import Foundation
@testable import TypeTypePlayerKit

enum WebMTestElements {
  static func element(_ id: UInt32, _ content: [UInt8]) -> [UInt8] {
    let name = [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: id >> $0) }.drop { $0 == 0 }
    let size = content.count
    return name + [0x10 | UInt8(size >> 24), UInt8(size >> 16 & 255), UInt8(size >> 8 & 255), UInt8(size & 255)] + content
  }

  static func number(_ id: UInt32, _ value: Int) -> [UInt8] {
    element(id, [24, 16, 8, 0].map { UInt8(value >> $0 & 255) })
  }

  static func float(_ id: UInt32, _ value: Float) -> [UInt8] {
    element(id, [24, 16, 8, 0].map { UInt8(value.bitPattern >> $0 & 255) })
  }

  // What YouTube declares for a 2160p60 HDR10 picture.
  static let hdrColour = number(0x55B1, 9) + number(0x55B9, 1) + number(0x55BA, 16) + number(0x55BB, 9)
    + number(0x55BC, 839) + number(0x55BD, 39)
    + element(0x55D0, float(0x55D1, 0.708) + float(0x55D2, 0.292) + float(0x55D3, 0.170) + float(0x55D4, 0.797)
      + float(0x55D5, 0.131) + float(0x55D6, 0.046) + float(0x55D7, 0.3127) + float(0x55D8, 0.3290)
      + float(0x55D9, 1_000) + float(0x55DA, 0.0001))

  static func initSegment(
    codec: String = "V_VP9",
    features: [UInt8]? = nil,
    colour: [UInt8]? = nil,
    cues: [Int] = [],
    extra: [UInt8] = []
  ) -> Data {
    let video = element(0xE0, number(0xB0, 3840) + number(0xBA, 2160) + (colour.map { element(0x55B0, $0) } ?? []))
    let entry = number(0xD7, 1) + number(0x83, 1) + element(0x86, Array(codec.utf8))
      + (features.map { element(0x63A2, $0) } ?? []) + video + extra
    let points = cues.flatMap { element(0xBB, number(0xB3, $0)) }
    let body = element(0x1549A966, number(0x2AD7B1, 1_000_000)) + element(0x1654AE6B, element(0xAE, entry))
      + (cues.isEmpty ? [] : element(0x1C53BB6B, points))
    return Data(element(0x1A45DFA3, number(0x4286, 1)) + [0x18, 0x53, 0x80, 0x67, 0x18, 0x13, 0xA7, 0x5B] + body)
  }

  static func cluster(at time: Int, _ blocks: [UInt8]) -> Data {
    Data(element(0x1F43B675, number(0xE7, time) + blocks))
  }

  static func simpleBlock(_ offset: Int, flags: UInt8 = 0x80, track: UInt8 = 1, _ bytes: [UInt8] = [7, 7]) -> [UInt8] {
    element(0xA3, [0x80 | track, UInt8(offset >> 8 & 255), UInt8(offset & 255), flags] + bytes)
  }
}
