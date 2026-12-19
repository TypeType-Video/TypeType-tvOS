import Foundation

public enum WebMInitSegment {
  // Holds one frame of every usual rate, 23.976 to 120, in whole ticks.
  static let timescale: UInt32 = 240_000

  static func matches(_ data: Data) -> Bool {
    data.starts(with: [0x1A, 0x45, 0xDF, 0xA3])
  }

  public static func tracks(in data: Data) throws -> [MP4TrackInfo] {
    try data.withUnsafeBytes { bytes in
      let reader = EBMLReader(bytes: bytes)
      let header = try reader.element(at: 0, limit: bytes.count)
      guard header.id == WebMID.header else { throw MP4Error.missingBox("EBML") }
      let segment = try reader.element(at: header.end, limit: bytes.count, clipped: true)
      guard segment.id == WebMID.segment else { throw MP4Error.missingBox("Segment") }
      var tick: UInt64 = 1_000_000
      var entries: [EBMLElement]?
      var starts: [Int64] = []
      var offset = segment.content.lowerBound
      while offset < segment.end {
        // Past the tracks, a part cut by the end of the data only costs the index.
        guard let element = try? reader.element(at: offset, limit: segment.end) else { break }
        switch element.id {
        case WebMID.info:
          for child in try reader.children(of: element) where child.id == WebMID.timecodeScale {
            tick = try reader.unsigned(child)
          }
        case WebMID.tracks:
          entries = try reader.children(of: element).filter { $0.id == WebMID.trackEntry }
        case WebMID.cues:
          starts = try cueTimes(reader, cues: element, tick: tick)
        default:
          break
        }
        if element.id == WebMID.cluster { break }
        offset = element.end
      }
      guard let entries else { throw MP4Error.missingBox("Tracks") }
      guard tick > 0, tick <= 1_000_000_000 else { throw MP4Error.invalidBox("TimecodeScale") }
      return try entries.compactMap { try track(reader, entry: $0, tick: tick, starts: starts) }
    }
  }

  static func time(_ timecode: Int64, tick: UInt64) -> Int64 {
    Int64((Double(timecode) * Double(tick) * Double(timescale) / 1_000_000_000).rounded())
  }

  private static func cueTimes(_ reader: EBMLReader, cues: EBMLElement, tick: UInt64) throws -> [Int64] {
    try reader.children(of: cues).filter { $0.id == WebMID.cuePoint }.compactMap { point in
      try reader.children(of: point).first { $0.id == WebMID.cueTime }
        .map { time(try reader.time($0), tick: tick) }
    }
  }

  private static func track(
    _ reader: EBMLReader,
    entry: EBMLElement,
    tick: UInt64,
    starts: [Int64]
  ) throws -> MP4TrackInfo? {
    let fields = Dictionary(try reader.children(of: entry).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    guard let type = fields[WebMID.trackType], try reader.unsigned(type) == 1 else { return nil }
    guard let number = fields[WebMID.trackNumber], let codec = fields[WebMID.codec],
      let video = fields[WebMID.video]
    else {
      throw MP4Error.missingBox("TrackEntry")
    }
    let codecName = String(decoding: reader.bytes[codec.content], as: UTF8.self)
    guard codecName == "V_VP9" else { throw MP4Error.unsupportedCodec(codecName) }
    guard fields[WebMID.contentEncodings] == nil else { throw MP4Error.unsupportedCodec("encrypted WebM") }
    let picture = Dictionary(try reader.children(of: video).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    guard let width = try picture[WebMID.width].map(reader.unsigned), let height = try picture[WebMID.height].map(reader.unsigned),
      (1...16_384).contains(width), (1...16_384).contains(height)
    else {
      throw MP4Error.invalidBox("Video")
    }
    let colour = try picture[WebMID.colour].map { try WebMColour(reader, element: $0) }
    let configuration = VP9Configuration(
      features: fields[WebMID.codecPrivate].map { Data(reader.bytes[$0.content]) },
      colour: colour,
      width: Int(width),
      height: Int(height)
    )
    return MP4TrackInfo(
      trackID: UInt32(clamping: try reader.unsigned(number)),
      kind: .video,
      timescale: timescale,
      codec: MP4FourCC("vp09"),
      configuration: configuration.record,
      width: Int(width),
      height: Int(height),
      channelCount: 0,
      sampleRate: 0,
      defaults: MP4SampleDefaults(),
      color: configuration.color(mastering: colour?.mastering, light: colour?.light),
      webM: WebMTiming(tick: tick, segmentStarts: starts)
    )
  }
}

public struct WebMTiming: Equatable, Sendable {
  let tick: UInt64
  let segmentStarts: [Int64]
}
