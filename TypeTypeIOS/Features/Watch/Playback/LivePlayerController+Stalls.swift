import Foundation

// Waiting for data once is life; twice, or for long, means the quality is too much for the connection. A quality
// picked by hand is left alone.
extension LivePlayerController {
  private static let longestStall: Duration = .seconds(8)

  func noteStall(_ playback: LiveNativePlayback) {
    guard playback.hasStarted, selectedVideoItag == nil, !audioOnly, !playback.isSettlingAfterSeek, providerBlock == nil
    else { return }
    playback.stalls += 1
    if playback.stalls >= 2, lowerQuality(of: playback, detail: "stalled twice") { return }
    highResolutionWatchdog?.cancel()
    highResolutionWatchdog = Task { [weak self, weak playback] in
      try? await Task.sleep(for: Self.longestStall)
      guard !Task.isCancelled, let self, let playback, nativePlayback === playback, state == .loading else { return }
      _ = lowerQuality(of: playback, detail: "stalled for long")
    }
  }

  private func lowerQuality(of playback: LiveNativePlayback, detail: String) -> Bool {
    guard let video = playback.preparation.video else { return false }
    if video.isHighResolution { return returnToStandardVideo(.connection, detail: detail) }
    let latest = videoCapabilities.throughput.latestBitsPerSecond()
    guard isAutomaticQuality, let limit = LiveAutomaticQuality.lowered(from: video.effectiveHeight, latest: latest),
      availableVideoSources.contains(where: { $0.effectiveHeight < video.effectiveHeight })
    else { return false }
    AppLogger.playback.notice(
      "automatic quality \(video.effectiveHeight) -> \(limit) \(detail, privacy: .public) at=\(self.position)"
    )
    automaticLimit = limit
    restartAtCurrentPosition(autoplay: playback.player.isMeantToPlay)
    return true
  }
}
