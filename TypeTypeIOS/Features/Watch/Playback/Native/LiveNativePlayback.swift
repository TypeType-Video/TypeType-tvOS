import TypeTypePlayerKit
import UIKit

@MainActor
final class LiveNativePlayback {
  let player: TypeTypePlayer
  let session: LiveSABRPlaybackSession?
  let preparation: LivePlaybackPreparation
  let pictureInPictureSource: LiveNativePictureInPictureSource
  let nowPlaying = LiveNowPlaying()
  let layerOwner: LiveNativeLayerOwner
  var hasStarted = false
  var stalls = 0
  private var lastSeek: ContinuousClock.Instant?
  private var screenObservations: [NSObjectProtocol] = []

  init(
    player: TypeTypePlayer,
    session: LiveSABRPlaybackSession?,
    preparation: LivePlaybackPreparation,
    pictureInPictureSource: LiveNativePictureInPictureSource
  ) {
    self.player = player
    self.session = session
    self.preparation = preparation
    self.pictureInPictureSource = pictureInPictureSource
    layerOwner = LiveNativeLayerOwner(layer: player.videoLayer)
    screenObservations = [
      observe(UIApplication.didEnterBackgroundNotification) { $0.enteredBackground() },
      observe(UIApplication.willEnterForegroundNotification) { $0.enteredForeground() },
    ]
  }

  private func observe(
    _ name: Notification.Name,
    _ action: @escaping @MainActor (TypeTypePlayer) -> Void
  ) -> NSObjectProtocol {
    NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak player] _ in
      MainActor.assumeIsolated {
        guard let player else { return }
        action(player)
      }
    }
  }

  var isSettlingAfterSeek: Bool {
    lastSeek.map { .now - $0 < .seconds(5) } ?? false
  }

  func report(_ time: TimeInterval) {
    Task { [session] in await session?.updatePlayerTime(time) }
  }

  func seek(to time: TimeInterval) {
    lastSeek = .now
    player.seek(to: time)
    Task { [session] in await session?.playerSeeked(to: time) }
  }

  func setRate(_ rate: Float) {
    player.setRate(rate)
    Task { [session] in await session?.updatePlaybackRate(rate) }
  }

  var switchesVideoInPlace: Bool { session == nil && !preparation.audioOnly }

  func setVideoEnabled(_ enabled: Bool) {
    player.setVideoEnabled(enabled)
  }

  func stop() {
    screenObservations.forEach(NotificationCenter.default.removeObserver)
    screenObservations = []
    nowPlaying.deactivate()
    player.stop()
    Task { [session] in await session?.release() }
  }
}
