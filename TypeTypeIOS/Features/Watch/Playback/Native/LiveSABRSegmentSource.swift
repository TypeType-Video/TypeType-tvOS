import Foundation
import TypeTypePlayerKit

final class LiveSABRSegmentSource: MediaSegmentSource, @unchecked Sendable {
  let trackKinds: [MP4TrackKind]
  private let session: LiveSABRPlaybackSession
  private let service: LivePlaybackServiceProtocol
  private let throughput: LiveThroughput?

  init(
    session: LiveSABRPlaybackSession,
    service: LivePlaybackServiceProtocol,
    audioOnly: Bool,
    throughput: LiveThroughput? = nil
  ) {
    self.session = session
    self.service = service
    self.throughput = throughput
    trackKinds = audioOnly ? [.audio] : [.video, .audio]
  }

  func initSegment(for kind: MP4TrackKind) async throws -> Data {
    try await replacingLostSession { snapshot in
      try await LiveSABRPendingResource.load(try Self.track(kind, in: snapshot).initURL, service: service)
    }
  }

  // Segments count from the video start and the server repositions on demand: a start outside the window is estimated
  // and the engine corrects it.
  func firstSequence(for kind: MP4TrackKind, at time: TimeInterval) async throws -> Int {
    let snapshot = try await session.snapshot()
    let targetMS = Int64(max(time, 0) * 1_000)
    let segments = try Self.track(kind, in: snapshot).segments
    if let known = segments.last(where: { $0.startMS <= targetMS && targetMS < $0.startMS + $0.durationMS }) {
      return known.sequence
    }
    guard let end = Self.endSegment(kind, in: snapshot), snapshot.durationMS > 0 else {
      throw LivePlaybackFailure.invalidSABRContract
    }
    let averageMS = Double(snapshot.durationMS) / Double(end)
    return min(max(Int(Double(targetMS) / averageMS) + 1, 1), Int(end))
  }

  func segment(for kind: MP4TrackKind, sequence: Int) async throws -> Data? {
    try await replacingLostSession(awaiting: kind, sequence: sequence) { snapshot in
      if let end = Self.endSegment(kind, in: snapshot), sequence > end {
        return nil
      }
      guard let url = try Self.track(kind, in: snapshot).mediaURL(sequence: sequence) else {
        throw LivePlaybackFailure.invalidSABRContract
      }
      return try await LiveSABRPendingResource.load(url, service: service, throughput: throughput)
    }
  }

  // Segments keep their numbers from one session to the next, so playback goes on with the one it was missing.
  private func replacingLostSession<T>(
    awaiting kind: MP4TrackKind? = nil, sequence: Int? = nil,
    _ load: (LiveSABRPlaybackSnapshot) async throws -> T
  ) async throws -> T {
    var renewals = 0
    while true {
      let snapshot = try await session.snapshot()
      do {
        return try await load(snapshot)
      } catch {
        guard renewals < 2, LiveSABRPlaybackSession.isLost(error) else { throw error }
        renewals += 1
        try await session.renew(
          after: snapshot.sessionID, awaiting: kind.map { $0 == .video ? .video : .audio }, sequence: sequence
        )
      }
    }
  }

  private static func endSegment(_ kind: MP4TrackKind, in snapshot: LiveSABRPlaybackSnapshot) -> Int? {
    let end = kind == .video ? snapshot.index?.tracks.video.endSegment : snapshot.index?.tracks.audio.endSegment
    guard let end, end > 0, end <= Int64(Int.max) else { return nil }
    return Int(end)
  }

  private static func track(
    _ kind: MP4TrackKind,
    in snapshot: LiveSABRPlaybackSnapshot
  ) throws -> LiveSABRTrackSnapshot {
    switch kind {
    case .audio:
      return snapshot.audio
    case .video:
      guard let video = snapshot.video else { throw LivePlaybackFailure.invalidSABRContract }
      return video
    }
  }
}
