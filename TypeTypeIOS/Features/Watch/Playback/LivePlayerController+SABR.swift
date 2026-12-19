import AVFoundation
import Foundation

extension LivePlayerController {
  func scheduleSABRRecoveryBudgetReset(
    for item: AVPlayerItem
  ) {
    guard preparation?.isSABR == true,
      sabrStallRecoveryCount > 0
    else {
      return
    }
    sabrRecoveryBudgetResetTask?.cancel()
    sabrRecoveryBudgetResetTask = Task {
      @MainActor [weak self, weak item] in
      do {
        try await Task.sleep(for: .seconds(
          Self.sabrRecoveryBudgetResetDelay
        ))
      } catch {
        return
      }
      guard let self, let item,
        player.currentItem === item,
        player.timeControlStatus == .playing,
        preparation?.isSABR == true
      else {
        return
      }
      sabrStallRecoveryCount = 0
      sabrRecoveryBudgetResetTask = nil
    }
  }

  func scheduleSABRStallRecovery(
    for item: AVPlayerItem
  ) {
    guard preparation?.isSABR == true,
      providerRecoveryDesiredAutoplay,
      sabrStallRecoveryCount < Self.maximumSABRStallRecoveries
    else {
      return
    }
    sabrStallRecoveryTask?.cancel()
    sabrStallRecoveryTask = Task { @MainActor [weak self, weak item] in
      do {
        try await Task.sleep(for: .seconds(
          Self.sabrStallRecoveryDelay
        ))
      } catch {
        return
      }
      guard let self, let item,
        player.currentItem === item,
        player.timeControlStatus != .playing,
        preparation?.isSABR == true,
        providerRecoveryDesiredAutoplay
      else {
        return
      }
      sabrStallRecoveryTask = nil
      // Offline: the player resumes on its own when the network is back; a new session only adds a slow round trip.
      if playbackServer?.isWaitingForNetwork() == true {
        scheduleSABRStallRecovery(for: item)
        return
      }
      recoverSABRFromStall()
    }
  }

  func recoverSABRFromStall() {
    guard let service, let stream,
      preparation?.isSABR == true,
      sabrStallRecoveryCount < Self.maximumSABRStallRecoveries
    else {
      return
    }
    sabrStallRecoveryCount += 1
    let restartTime = max(position, 0)
    state = .loading
    AppLogger.app.info(
      "Recovering stalled SABR playback at \(restartTime, privacy: .public)s (attempt \(self.sabrStallRecoveryCount, privacy: .public))."
    )
    loadTask?.cancel()
    loadTask = Task { @MainActor [weak self] in
      guard let self else { return }
      do {
        let recoveredPreparation = try service.prepare(
          stream: stream,
          sourceURL: video.url,
          preferences: preferences
        )
        guard !Task.isCancelled else { return }
        resetProviderRecoveryState(
          for: recoveredPreparation,
          autoplay: true
        )
        try await installWithProviderFallback(
          recoveredPreparation,
          autoplay: true,
          seekOverride: restartTime
        )
        sabrOfflineRetries = 0
      } catch is CancellationError {
        return
      } catch {
        Self.logPreparationFailure(error)
        if Self.isTransientStartupFailure(error),
          providerRecoveryDesiredAutoplay,
          sabrOfflineRetries < Self.maximumSABROfflineRetries {
          sabrOfflineRetries += 1
          sabrStallRecoveryCount = max(sabrStallRecoveryCount - 1, 0)
          state = .loading
          try? await Task.sleep(for: .seconds(Self.sabrOfflineRetryDelay))
          guard !Task.isCancelled else { return }
          recoverSABRFromStall()
          return
        }
        sabrOfflineRetries = 0
        fail(with: error)
      }
    }
  }

  func seekSABR(
    to seconds: TimeInterval,
    autoplay: Bool?
  ) {
    guard let playbackServer else { return }
    seekTask?.cancel()
    let shouldAutoplay = autoplay
      ?? (
        providerRecoveryDesiredAutoplay
          || player.timeControlStatus == .playing
          || state == .playing
      )
    state = .loading
    LivePlaybackDebugTrace.note("seek requested to=\(Int(seconds)) from=\(Int(position))")
    seekTask = Task { @MainActor [weak self] in
      guard let self else { return }
      do {
        let assetURL = try await LivePlaybackDebugTrace.measure("sabr seek") {
          try await playbackServer.seekSABR(to: seconds)
        }
        try Task.checkCancellation()
        playbackTimeOffset = playbackServer.sabrPlaybackStartTime
        LivePlaybackDebugTrace.note("seek installed offset=\(Int(playbackTimeOffset))")
        position = seconds
        pendingSeek = playbackTimeOffset == 0 ? seconds : nil
        installPlayerItem(
          at: assetURL,
          autoplay: shouldAutoplay
        )
        reportPlaybackSessionProgress()
      } catch is CancellationError {
        return
      } catch {
        LivePlaybackDebugTrace.note("seek failed \(error)")
        state = player.timeControlStatus == .playing
          ? .playing
          : .paused
      }
    }
  }

  private static let sabrStallRecoveryDelay: TimeInterval = 8
  static let sabrOfflineRetryDelay: TimeInterval = 5
  static let maximumSABROfflineRetries = 24
  private static let sabrRecoveryBudgetResetDelay: TimeInterval = 30
  private static let maximumSABRStallRecoveries = 2
}
