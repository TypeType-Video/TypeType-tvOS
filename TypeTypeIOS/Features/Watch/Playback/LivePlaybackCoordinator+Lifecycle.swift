import Foundation

extension LivePlaybackCoordinator {
  func expand() {
    guard hasActivePlayback else { return }
    presentation = .expanded
  }

  func minimize() {
    guard hasActivePlayback else { return }
    guard keepsPlayingOnLeave, controller?.state == .playing || controller?.state == .paused
    else {
      close()
      return
    }
    controller?.flushHistory()
    startSystemPictureInPicture()
    presentation = .mini
  }

  func startSystemPictureInPicture() {
    guard let controller else { return }
    // Audio-only has no video layer: the PiP window would come up empty and without its close button.
    guard !controller.audioOnly else { return }
    let posterURL = currentVideo?.thumbnail
    controller.pictureInPicture.onChange = { [weak self] in
      self?.objectWillChange.send()
    }
    let pip = controller.pictureInPicture
    let start = { [weak self] in
      pip.start(
        onRestore: { [weak self] in self?.restoreFromPictureInPicture() },
        onClose: { [weak self] in self?.close() }
      )
    }
    // Started on the same turn when it can: a start that waits may find the player already off screen, and the
    // system then refuses it without a word.
    if pip.usesNativeContent || pip.hasPoster(for: posterURL) {
      start()
      return
    }
    // The placeholder goes in the layer before the start: the system refuses PiP on an empty layer.
    Task {
      await pip.loadPoster(url: posterURL)
      start()
    }
  }

  func close() {
    clearQueue()
    endRuntime(preservingPersistedQueue: false)
  }

  func endSession() {
    endRuntime(preservingPersistedQueue: true)
    queue = .empty
    activeScope = nil
    restoredScope = nil
    persistenceEnabled = false
  }

  func forgetServer(_ serverID: String) {
    if activeScope?.serverID == serverID {
      endRuntime(preservingPersistedQueue: false)
      queue = .empty
      activeScope = nil
      restoredScope = nil
      persistenceEnabled = false
    }
    queueStore.clear(serverID: serverID)
  }

  func applySettings(_ settings: LiveSettings) {
    hiddenVideos?.hidesMembersOnly = settings.hideMembersOnlyContent ?? false
    if let seconds = settings.autoplayCountdownSeconds {
      appPreferences.update { $0.playerAutoplayCountdownSeconds = min(max(seconds, 0), 60) }
    }
    keepsPlayingOnLeave = settings.miniPlayerEnabled ?? true
    applyPersistencePolicy(enabled: !settings.disableWatchHistory)
    controller?.applySettings(settings)
  }

  func retryAfterNetworkRecovery() {
    controller?.retryAfterNetworkRecovery()
  }

  func replacePlayback(
    with video: LiveVideoItem,
    autoplay: Bool,
    opened: Bool = false,
    start: TimeInterval? = nil,
    offline: LiveOfflinePlaybackItem? = nil
  ) {
    playbackGeneration += 1
    let generation = playbackGeneration
    controller?.pictureInPicture.bringInline()
    controller?.stop()
    prewarmNextQueueEntry()
    let next = playerFactory(video, autoplay)
    next.followsAutoplayOnOpen = opened
    next.requestedStart = start
    next.onPlaybackEnded = { [weak self, weak next] in
      guard let self, self.controller === next,
        self.playbackGeneration == generation
      else {
        return
      }
      self.handlePlaybackEnded()
    }
    next.onNearEnd = { [weak self, weak next] in
      guard let self, self.controller === next,
        self.playbackGeneration == generation
      else {
        return
      }
      self.prewarmNextQueueSession()
    }
    next.onUnavailable = { [weak self, weak next] in
      guard let self, self.controller === next,
        self.playbackGeneration == generation
      else {
        return
      }
      self.skipUnavailable()
    }
    next.onMetadataResolved = { [weak self, weak next] resolved in
      guard let self, self.controller === next,
        self.playbackGeneration == generation
      else {
        return
      }
      self.acceptResolvedMetadata(resolved)
    }
    if queue.isActive {
      next.queueNavigation = LiveQueueNavigation(
        hasNext: { [weak self] in self?.queue.nextIndex != nil },
        hasPrevious: { [weak self] in (self?.queue.currentIndex ?? 0) > 0 },
        next: { [weak self] in
          guard let self, let index = self.queue.nextIndex else { return }
          self.playFromRemote(index: index)
        },
        previous: { [weak self] in
          guard let self, self.queue.currentIndex > 0 else { return }
          self.playFromRemote(index: self.queue.currentIndex - 1)
        }
      )
    }
    currentVideo = video
    controller = next
    if let offline {
      Task { await next.installOffline(stream: offline.watchStream, fileURL: offline.fileURL) }
    } else {
      Task { await next.loadIfNeeded() }
    }
  }

  func acceptResolvedMetadata(_ video: LiveVideoItem) {
    currentVideo = video
    guard queue.isActive,
      queue.videos.indices.contains(queue.currentIndex),
      queue.videos[queue.currentIndex].url == video.url
    else {
      return
    }
    queue.videos[queue.currentIndex] = video
    touchAndPersist()
  }
}
