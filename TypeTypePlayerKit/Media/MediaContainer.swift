import Foundation

enum MediaContainer {
  static func tracks(in data: Data) throws -> [MP4TrackInfo] {
    WebMInitSegment.matches(data) ? try WebMInitSegment.tracks(in: data) : try MP4InitSegment.tracks(in: data)
  }

  static func samples(in data: Data, track: MP4TrackInfo) throws -> [MP4Sample] {
    if track.webM != nil { return try WebMCluster.samples(in: data, track: track) }
    return try MP4Fragment.samples(in: data, tracks: [track])[track.trackID] ?? []
  }
}
