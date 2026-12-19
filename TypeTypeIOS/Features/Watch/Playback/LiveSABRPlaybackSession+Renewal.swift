import Foundation

extension LiveSABRPlaybackSession {
  // The server forgets a session left alone, after a long pause for example.
  static func isLost(_ error: Error) -> Bool {
    guard let error = error as? NetworkError else { return false }
    if error.isProviderBlock { return true }
    guard case let .statusCode(status, _, code) = error else { return false }
    return ["sabr_session_expired", "sabr_session_failed"].contains(code)
      || ([404, 409, 410].contains(status) && code == nil)
  }

  // Audio and video lose the session together: the first one replaces it for both.
  func renew(
    after lostSessionID: String, awaiting kind: LiveSABRTrackKind? = nil, sequence: Int? = nil
  ) async throws {
    if let kind, let sequence { awaitedSequences[kind] = sequence }
    if let renewalTask { return try await renewalTask.value }
    guard let lost = control, lost.sessionID == lostSessionID else { return }
    AppLogger.playback.notice("sabr session lost, opening another at \(self.playerTimeMS)ms")
    let task = Task { try await replace(lost) }
    renewalTask = task
    defer {
      renewalTask = nil
      awaitedSequences = [:]
    }
    try await task.value
  }

  private func replace(_ lost: LiveSABRPlaybackControl) async throws {
    stopMaintenance()
    cancelWindowLoad()
    let next = try await openControl(
      videoItag: lost.videoItag, audioItag: lost.audioItag, audioTrackID: lost.audioTrackID
    )
    adopt(next)
    resetWindow()
    recoveryCount = 0
    _ = try await loadWindow()
    _ = try await loadIndexedSnapshot()
    if let earlier = startBeforeAwaitedSegments() { _ = try await seek(to: earlier) }
  }

  // A segment number estimated after a seek can fall just before the new session, which never goes back by itself.
  private func startBeforeAwaitedSegments() -> TimeInterval? {
    guard !preparation.stream.isLive else { return nil }
    let starts = awaitedSequences.compactMap { kind, sequence -> Double? in
      guard let first = (kind == .video ? video : audio)?.segments.first, sequence < first.sequence else { return nil }
      let averageMS = Double(first.startMS) / Double(first.sequence - 1)
      return Double(first.startMS) - (Double(first.sequence - sequence) - 0.5) * averageMS
    }
    return starts.min().map { max($0, 0) / 1_000 }
  }

  func openControl(
    videoItag: Int, audioItag: Int, audioTrackID: String?
  ) async throws -> LiveSABRPlaybackControl {
    guard let providerBlockHandler else {
      return try await createControl(videoItag: videoItag, audioItag: audioItag, audioTrackID: audioTrackID)
    }
    return try await LiveProviderBlock.waitOut(onWait: { providerBlockHandler($0) }) {
      try await createControl(videoItag: videoItag, audioItag: audioItag, audioTrackID: audioTrackID)
    }
  }
}
