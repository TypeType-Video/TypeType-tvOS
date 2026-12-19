import Foundation
import TypeTypePlayerKit

extension LivePlayerController {
  static let nativePlaybackKey = "typetype.player.native"

  func playsNatively(_ preparation: LivePlaybackPreparation) -> Bool {
    guard !preparation.stream.isLive, usesNativePlayer else { return false }
    if preparation.isSABR { return true }
    if case .separateProgressive? = preparation.providerPlayback { return true }
    return false
  }

  var usesNativePlayer: Bool {
    !nativeFallbackUsed && !airPlay.isActive
      && UserDefaults.standard.object(forKey: Self.nativePlaybackKey) as? Bool ?? true
  }

  func installNative(
    _ preparation: LivePlaybackPreparation,
    service: LivePlaybackServiceProtocol,
    startTime: TimeInterval,
    autoplay: Bool,
    generation: Int
  ) async throws {
    armHighResolutionWatchdog(for: preparation)
    let (source, session) = try await nativeSource(for: preparation, service: service, generation: generation)
    startupTrace.mark("session")
    let player = TypeTypePlayer(source: source)
    let pictureInPicture = LiveNativePictureInPictureSource(
      setPlaying: { [weak self] playing in
        Task { @MainActor [weak self] in self?.setNativePlaying(playing) }
      },
      skip: { [weak self] seconds in
        Task { @MainActor [weak self] in
          guard let self else { return }
          seek(to: position + seconds)
        }
      }
    )
    let playback = LiveNativePlayback(
      player: player,
      session: session,
      preparation: preparation,
      pictureInPictureSource: pictureInPicture
    )
    player.onStart = { [weak self, weak playback] in
      guard let self, let playback, nativePlayback === playback else { return }
      nativeDidStart(playback)
    }
    player.onStateChange = { [weak self, weak playback] newState in
      guard let self, let playback, nativePlayback === playback else { return }
      nativeStateChanged(newState, playback: playback)
    }
    player.onTime = { [weak self, weak playback] time in
      guard let self, let playback, nativePlayback === playback else { return }
      handleTimeTick(time)
    }
    player.isMuted = muted || sponsorMutedRange != nil
#if os(tvOS)
    await player.prepareDisplay { await LiveDisplayMode.match($0, rate: $1) }
    guard generation == loadGeneration else {
      playback.stop()
      throw CancellationError()
    }
#endif
    nativePlayback = playback
    playback.setRate(playbackRate)
    playbackTimeOffset = 0
    position = startTime
    startupTrace.mark("item")
    player.start(at: startTime, autoplay: autoplay)
  }

  private func nativeSource(
    for preparation: LivePlaybackPreparation,
    service: LivePlaybackServiceProtocol,
    generation: Int
  ) async throws -> (MediaSegmentSource, LiveSABRPlaybackSession?) {
    guard preparation.isSABR else {
      guard let source = LiveProviderSegmentSource(preparation: preparation, service: service) else {
        throw LivePlaybackFailure.invalidPlaylist
      }
      return (source, nil)
    }
    let session = LiveSABRPlaybackSession(
      service: service,
      preparation: preparation,
      maintenanceFailureHandler: { [weak self] error in
        Task { @MainActor [weak self] in
          self?.fallBackFromNative(reason: String(describing: error))
        }
      },
      providerBlockHandler: providerBlockHandler(generation: generation)
    )
    let snapshot: LiveSABRPlaybackSnapshot
    do {
      snapshot = try await session.start()
    } catch {
      await session.release()
      throw error
    }
    guard generation == loadGeneration, snapshot.isIndexedVOD else {
      await session.release()
      throw generation == loadGeneration ? LivePlaybackFailure.invalidSABRContract : CancellationError()
    }
    let source = LiveSABRSegmentSource(
      session: session,
      service: service,
      audioOnly: preparation.audioOnly,
      throughput: videoCapabilities.throughput
    )
    return (source, session)
  }

  private func nativeDidStart(_ playback: LiveNativePlayback) {
    playback.hasStarted = true
    highResolutionWatchdog?.cancel()
    highResolutionWatchdog = nil
    playback.nowPlaying.activate(
      title: stream?.title ?? video.title,
      artist: stream?.uploaderName ?? video.uploaderName,
      duration: duration,
      artworkURL: video.thumbnail,
      commands: LiveNowPlaying.Commands(
        play: { [weak self] in self?.setNativePlaying(true) },
        pause: { [weak self] in self?.setNativePlaying(false) },
        seek: { [weak self] time in self?.seek(to: time) },
        skip: { [weak self] seconds in
          guard let self else { return }
          seek(to: position + seconds)
        },
        next: queueNavigation.flatMap { $0.hasNext() ? $0.next : nil },
        previous: queueNavigation.flatMap { $0.hasPrevious() ? $0.previous : nil },
        isLive: stream?.isLive == true
      )
    )
    startupTrace.mark("ready")
    reloadNativeSubtitles()
    if let total = startupTrace.finish(source: video.url) {
      lastStartupMilliseconds = total
      startupWatchdog?.cancel()
    }
  }

  private func setNativePlaying(_ playing: Bool) {
    AppLogger.playback
      .info("native setPlaying=\(playing, privacy: .public) state=\(String(describing: self.state), privacy: .public)")
    guard nativePlayback != nil, playing != (state == .playing) else { return }
    togglePlayback()
  }

  private func nativeStateChanged(_ newState: TypeTypePlayerState, playback: LiveNativePlayback) {
    defer {
      playback.pictureInPictureSource.update(duration: duration, paused: state != .playing)
      pictureInPicture.invalidatePlaybackState()
      playback.nowPlaying.update(
        elapsed: playback.player.currentTime,
        rate: state == .playing ? playbackRate : 0,
        duration: duration
      )
    }
    switch newState {
    case .idle:
      break
    case .buffering:
      if state == .playing { noteHighResolutionStall(playback) }
      if state != .loading { state = .loading }
    case .playing:
      if state != .playing { state = .playing }
      startPlaybackSessionIfNeeded()
    case .paused:
      let paused: State = playback.hasStarted ? .paused : .ready
      if state != paused { state = paused }
    case .ended:
      nativePlaybackEnded()
    case let .failed(reason):
      if highResolutionFailed(playback.player.failure, detail: reason) { return }
      fallBackFromNative(reason: reason)
    }
  }

  private func nativePlaybackEnded() {
    state = .paused
    recordHistoryIfNeeded(force: true)
    reportPlaybackSessionProgress()
    stopPlaybackSession()
    if loopsPlayback {
      replay()
    } else {
      onPlaybackEnded?()
    }
  }

  func fallBackFromNative(reason: String) {
    guard let playback = nativePlayback else { return }
    if highResolutionFailed(nil, detail: reason) { return }
    AppLogger.playback.error(
      "Native playback failed in fullscreen=\(self.isPresentingFullscreen, privacy: .public), using AVPlayer: \(reason, privacy: .public)"
    )

    let resumeAt = playback.hasStarted ? position : playback.preparation.resumeTime
    let autoplay = providerRecoveryDesiredAutoplay || state == .playing || !playback.hasStarted
    playback.stop()
    nativePlayback = nil
    nativeFallbackUsed = true
    state = .loading
    loadTask?.cancel()
    loadTask = Task { [weak self] in
      guard let self else { return }
      do {
        try await install(playback.preparation, autoplay: autoplay, seekOverride: resumeAt)
      } catch is CancellationError {
        return
      } catch {
        state = .failed(Self.message(for: error))
        stopPlaybackSession()
      }
    }
  }

  func stopNative() {
    nativeSubtitles.clear()
    logVideoReport()
    nativePlayback?.stop()
    nativePlayback = nil
  }
}
