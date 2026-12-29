import Foundation

extension LiveSABRPlaybackSession {
  // What lies between two separate windows was never received: keeping both would report it as buffered.
  static func touches(_ current: LiveSABRTrackSnapshot, _ incoming: LiveSABRWindowTrack) -> Bool {
    guard let first = incoming.segments.first, let last = incoming.segments.last else { return true }
    return first.startMS <= current.endMS + segmentOverlapToleranceMS
      && last.startMS + last.durationMS + segmentOverlapToleranceMS >= current.startMS
  }

  static func retainedLiveSegments(
    _ segments: [LiveSABRMediaSegment],
    playerTimeMS: Int64,
    seekableStartMS: Int64?
  ) -> [LiveSABRMediaSegment] {
    guard !segments.isEmpty else { return [] }
    let playbackFloor = max(
      playerTimeMS - backBufferMS - liveRetentionMarginMS,
      0
    )
    let floor = max(playbackFloor, seekableStartMS ?? 0)
    let retained = segments.filter {
      $0.startMS + $0.durationMS > floor
    }
    let usable = retained.isEmpty
      ? Array(segments.suffix(1))
      : retained
    return Array(usable.suffix(maximumRetainedLiveSegments))
  }

  private static let liveRetentionMarginMS: Int64 = 10_000
  private static let maximumRetainedLiveSegments = 1_024
}
