import Foundation

struct WebMColour {
  var matrix = 2
  var transfer = 2
  var primaries = 2
  var bitsPerChannel = 0
  var isFullRange = false
  var mastering: Data?
  var light: Data?

  init(_ reader: EBMLReader, element: EBMLElement) throws {
    var maximum: UInt64 = 0
    var average: UInt64 = 0
    for child in try reader.children(of: element) {
      switch child.id {
      case 0x55B1: matrix = Int(clamping: try reader.unsigned(child))
      case 0x55B2: bitsPerChannel = Int(clamping: try reader.unsigned(child))
      case 0x55B9: isFullRange = try reader.unsigned(child) == 2
      case 0x55BA: transfer = Int(clamping: try reader.unsigned(child))
      case 0x55BB: primaries = Int(clamping: try reader.unsigned(child))
      case 0x55BC: maximum = try reader.unsigned(child)
      case 0x55BD: average = try reader.unsigned(child)
      case 0x55D0: mastering = try Self.mastering(reader, element: child)
      default: break
      }
    }
    if maximum > 0 || average > 0 {
      light = Self.bigEndian([UInt16(clamping: maximum), UInt16(clamping: average)])
    }
  }

  // The 24 bytes Core Media takes: green, blue, red and white points, then the luminance range.
  private static func mastering(_ reader: EBMLReader, element: EBMLElement) throws -> Data? {
    var values: [UInt32: Double] = [:]
    for child in try reader.children(of: element) where (0x55D1...0x55DA).contains(child.id) {
      values[child.id] = try reader.float(child)
    }
    guard values.count == 10, values.values.allSatisfy({ $0.isFinite && $0 >= 0 }) else { return nil }
    let points: [UInt32] = [0x55D3, 0x55D4, 0x55D5, 0x55D6, 0x55D1, 0x55D2, 0x55D7, 0x55D8]
    let luminances: [UInt32] = [0x55D9, 0x55DA]
    return bigEndian(points.map { UInt16(min((values[$0] ?? 0) * 50_000, 65_535).rounded()) })
      + bigEndian(luminances.map { UInt32(min((values[$0] ?? 0) * 10_000, 4e9).rounded()) })
  }

  private static func bigEndian<Value: FixedWidthInteger>(_ values: [Value]) -> Data {
    values.reduce(into: Data()) { data, value in
      withUnsafeBytes(of: value.bigEndian) { data.append(contentsOf: $0) }
    }
  }
}
