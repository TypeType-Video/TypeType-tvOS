import Foundation

enum WebMCluster {
  static func samples(in data: Data, track: MP4TrackInfo) throws -> [MP4Sample] {
    guard let timing = track.webM else { throw MP4Error.missingBox("Segment") }
    let frames = try data.withUnsafeBytes { bytes in
      try Self.frames(EBMLReader(bytes: bytes), trackNumber: UInt64(track.trackID))
    }
    let times = frames.map { WebMInitSegment.time($0.timecode, tick: timing.tick) }
    let cadence = FrameCadence(times: times, timescale: track.timescale)
    let nextStart = times.last.flatMap { last in timing.segmentStarts.first { $0 > last } }
    return frames.indices.map { index in
      let time = cadence.time(at: index)
      let next = index + 1 < frames.count ? cadence.time(at: index + 1) : nil
      let duration = next.map { $0 - time } ?? cadence.lastDuration(until: nextStart)
      return MP4Sample(
        offset: frames[index].range.lowerBound,
        size: frames[index].range.count,
        decodeTime: time,
        duration: UInt32(clamping: max(duration, 1)),
        compositionOffset: 0,
        isSync: frames[index].isSync
      )
    }
  }

  private struct Frame {
    let timecode: Int64
    let range: Range<Int>
    let isSync: Bool
  }

  private static func frames(_ reader: EBMLReader, trackNumber: UInt64) throws -> [Frame] {
    var frames: [Frame] = []
    var offset = 0
    while offset < reader.bytes.count {
      let element = try reader.element(at: offset, limit: reader.bytes.count)
      offset = element.end
      guard element.id == WebMID.cluster else { continue }
      var base: Int64 = 0
      for child in try reader.children(of: element) {
        switch child.id {
        case WebMID.timecode:
          base = try reader.time(child)
        case WebMID.simpleBlock:
          try append(reader, block: child, base: base, isSync: nil, track: trackNumber, to: &frames)
        case WebMID.blockGroup:
          let group = try reader.children(of: child)
          guard let block = group.first(where: { $0.id == WebMID.block }) else {
            throw MP4Error.missingBox("Block")
          }
          let isSync = !group.contains { $0.id == WebMID.referenceBlock }
          try append(reader, block: block, base: base, isSync: isSync, track: trackNumber, to: &frames)
        default:
          break
        }
      }
    }
    guard zip(frames, frames.dropFirst()).allSatisfy({ $0.timecode < $1.timecode }) else {
      throw MP4Error.invalidBox("Cluster times")
    }
    return frames
  }

  private static func append(
    _ reader: EBMLReader,
    block: EBMLElement,
    base: Int64,
    isSync: Bool?,
    track: UInt64,
    to frames: inout [Frame]
  ) throws {
    let number = try reader.number(at: block.content.lowerBound, limit: block.end, longest: 8, keepsMarker: false)
    let start = block.content.lowerBound + number.length
    guard start + 3 < block.end else { throw MP4Error.truncated }
    guard number.value == track else { return }
    let relative = Int16(bitPattern: UInt16(reader.bytes[start]) << 8 | UInt16(reader.bytes[start + 1]))
    let flags = reader.bytes[start + 2]
    guard flags & 0x06 == 0 else { throw MP4Error.invalidBox("laced Block") }
    frames.append(
      Frame(
        timecode: base + Int64(relative),
        range: (start + 3)..<block.end,
        isSync: isSync ?? (flags & 0x80 != 0)
      )
    )
  }
}
