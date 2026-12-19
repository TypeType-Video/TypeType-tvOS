import Foundation
import TypeTypePlayerKit
import UIKit

// Above 1080p a video only plays through the VP9 decoder. Whatever goes wrong there ends once in the H.264 version, at
// the same place.
extension LivePlayerController {
  enum StandardVideoReason: Equatable {
    case decoder
    case tooHeavy
    case connection
  }

  static let highResolutionStartBudget: Duration = .seconds(15)
  private static let longestStall: Duration = .seconds(8)

  var allowsHighResolution: Bool {
    standardVideoReason == nil && usesNativePlayer
  }

  var offeredHighResolutionSources: [LivePlaybackVideoSource] {
    guard let stream, !stream.isLive, standardVideoReason != .decoder, usesNativePlayer else { return [] }
    return videoCapabilities.highResolutionSources(in: stream.allVideoSources)
  }

  // Picked by hand, a quality gets its chance again, and so does the automatic choice.
  func reconsiderHighResolution(for source: LivePlaybackVideoSource?) {
    guard standardVideoReason != .decoder, source?.isHighResolution != false else { return }
    standardVideoReason = nil
  }

  func armHighResolutionWatchdog(for playback: LivePlaybackPreparation) {
    highResolutionWatchdog?.cancel()
    highResolutionWatchdog = nil
    guard playback.video?.isHighResolution == true, !playback.audioOnly else { return }
    highResolutionWatchdog = Task { [weak self] in
      try? await Task.sleep(for: Self.highResolutionStartBudget)
      guard !Task.isCancelled, let self, nativePlayback?.hasStarted != true else { return }
      _ = returnToStandardVideo(.connection, detail: "no picture in time")
    }
  }

  func highResolutionFailed(_ error: Error?, detail: String) -> Bool {
    switch error as? VideoDecoderFailure {
    case .refused:
      // Off screen the system refuses every decoder, which says nothing about the device.
      if UIApplication.shared.applicationState != .background { videoCapabilities.noteRefusal() }
      return returnToStandardVideo(.decoder, detail: detail)
    case .broken, .sessionLost:
      return returnToStandardVideo(.decoder, detail: detail)
    case .tooSlow:
      if let tier = preparation?.video?.tier { videoCapabilities.noteTooHeavy(tier) }
      return returnToStandardVideo(.tooHeavy, detail: detail)
    case nil:
      return returnToStandardVideo(.connection, detail: detail)
    }
  }

  // Waiting for data once is life; twice, or for long, means this quality is too much for the connection. A quality
  // picked by hand is left alone.
  func noteHighResolutionStall(_ playback: LiveNativePlayback) {
    guard playback.hasStarted, playback.preparation.video?.isHighResolution == true, selectedVideoItag == nil,
      !playback.isSettlingAfterSeek, providerBlock == nil
    else { return }
    playback.stalls += 1
    if playback.stalls >= 2 {
      _ = returnToStandardVideo(.connection, detail: "stalled twice")
      return
    }
    highResolutionWatchdog?.cancel()
    highResolutionWatchdog = Task { [weak self, weak playback] in
      try? await Task.sleep(for: Self.longestStall)
      guard !Task.isCancelled, let self, let playback, nativePlayback === playback, state == .loading else { return }
      _ = returnToStandardVideo(.connection, detail: "stalled for long")
    }
  }

  func returnToStandardVideo(_ reason: StandardVideoReason, detail: String) -> Bool {
    guard let video = preparation?.video, video.isHighResolution, standardVideoReason == nil, !isTornDown else {
      return false
    }
    highResolutionWatchdog?.cancel()
    highResolutionWatchdog = nil
    standardVideoReason = reason
    let hasStarted = nativePlayback?.hasStarted == true
    let resumeAt = hasStarted ? position : preparation?.resumeTime ?? position
    let autoplay = nativePlayback?.player.isMeantToPlay ?? true
    AppLogger.playback.error(
      "back to 1080p: \(String(describing: reason), privacy: .public) \(detail, privacy: .public) was=\(video.displayName, privacy: .public) itag=\(video.itag) at=\(resumeAt)"
    )
    // Whoever picked 4K by hand gets the closest thing to it, not a lower default quality.
    let replacement = selectedVideoItag == nil ? nil : availableVideoSources.last { !$0.isHighResolution }
    selectedVideoItag = replacement?.itag
    selectedVideoSourceID = replacement?.selectionID
    position = resumeAt
    if startupTrace.isRunning { armStartupWatchdog() }
    restartAtCurrentPosition(autoplay: autoplay)
    return true
  }

  func logVideoReport() {
    guard let playback = nativePlayback, playback.preparation.video?.isHighResolution == true else { return }
    Task {
      guard let report = await playback.player.videoReport() else { return }
      AppLogger.playback.notice(
        "video report codec=\(report.codec, privacy: .public) \(report.width)x\(report.height) hdr=\(report.isHDR) shown=\(report.shownFrames) dropped=\(report.droppedFrames) failed=\(report.failedFrames)"
      )
    }
  }
}
