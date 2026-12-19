import Foundation

struct EBMLElement: Equatable {
  let id: UInt32
  let content: Range<Int>

  var end: Int { content.upperBound }
}

struct EBMLReader {
  let bytes: UnsafeRawBufferPointer

  // `clipped`: a WebM segment declares the size of the whole file, far past the few bytes at hand.
  func element(at offset: Int, limit: Int, clipped: Bool = false) throws -> EBMLElement {
    let id = try number(at: offset, limit: limit, longest: 4, keepsMarker: true)
    let size = try number(at: offset + id.length, limit: limit, longest: 8, keepsMarker: false)
    let start = offset + id.length + size.length
    let isUnknown = size.value == (UInt64(1) << (7 * size.length)) - 1
    if isUnknown { return EBMLElement(id: UInt32(id.value), content: start..<limit) }
    if size.value > UInt64(limit - start) {
      guard clipped else { throw MP4Error.truncated }
      return EBMLElement(id: UInt32(id.value), content: start..<limit)
    }
    return EBMLElement(id: UInt32(id.value), content: start..<(start + Int(size.value)))
  }

  func children(of parent: EBMLElement) throws -> [EBMLElement] {
    var result: [EBMLElement] = []
    var offset = parent.content.lowerBound
    while offset < parent.end {
      let child = try element(at: offset, limit: parent.end)
      result.append(child)
      offset = child.end
    }
    return result
  }

  func unsigned(_ element: EBMLElement) throws -> UInt64 {
    guard element.content.count <= 8 else { throw MP4Error.invalidBox("EBML integer") }
    return bytes[element.content].reduce(0) { $0 << 8 | UInt64($1) }
  }

  // Bounded so that no damaged file can overflow the sums made with it.
  func time(_ element: EBMLElement) throws -> Int64 {
    let value = try unsigned(element)
    guard value < 1 << 40 else { throw MP4Error.invalidBox("EBML time") }
    return Int64(value)
  }

  func float(_ element: EBMLElement) throws -> Double {
    let raw = try unsigned(element)
    switch element.content.count {
    case 0: return 0
    case 4: return Double(Float(bitPattern: UInt32(raw)))
    case 8: return Double(bitPattern: raw)
    default: throw MP4Error.invalidBox("EBML float")
    }
  }

  func number(
    at offset: Int,
    limit: Int,
    longest: Int,
    keepsMarker: Bool
  ) throws -> (value: UInt64, length: Int) {
    guard offset >= 0, offset < limit, limit <= bytes.count else { throw MP4Error.truncated }
    let first = bytes[offset]
    let length = first.leadingZeroBitCount + 1
    guard length <= longest else { throw MP4Error.invalidBox("EBML number") }
    guard offset + length <= limit else { throw MP4Error.truncated }
    let marker = UInt8(0x80) >> (length - 1)
    var value = UInt64(keepsMarker ? first : first & ~marker)
    for index in 1..<max(length, 1) where length > 1 {
      value = value << 8 | UInt64(bytes[offset + index])
    }
    return (value, length)
  }
}

enum WebMID {
  static let header: UInt32 = 0x1A45DFA3
  static let segment: UInt32 = 0x18538067
  static let info: UInt32 = 0x1549A966
  static let timecodeScale: UInt32 = 0x2AD7B1
  static let tracks: UInt32 = 0x1654AE6B
  static let trackEntry: UInt32 = 0xAE
  static let trackNumber: UInt32 = 0xD7
  static let trackType: UInt32 = 0x83
  static let codec: UInt32 = 0x86
  static let codecPrivate: UInt32 = 0x63A2
  static let contentEncodings: UInt32 = 0x6D80
  static let video: UInt32 = 0xE0
  static let width: UInt32 = 0xB0
  static let height: UInt32 = 0xBA
  static let colour: UInt32 = 0x55B0
  static let cues: UInt32 = 0x1C53BB6B
  static let cuePoint: UInt32 = 0xBB
  static let cueTime: UInt32 = 0xB3
  static let cluster: UInt32 = 0x1F43B675
  static let timecode: UInt32 = 0xE7
  static let simpleBlock: UInt32 = 0xA3
  static let blockGroup: UInt32 = 0xA0
  static let block: UInt32 = 0xA1
  static let referenceBlock: UInt32 = 0xFB
}
