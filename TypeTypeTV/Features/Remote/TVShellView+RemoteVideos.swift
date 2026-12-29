import SwiftUI

extension TVShellView {
  func closePlayer() {
    guard playing != nil else { return }
    let playback = coordinator.dependencies.playbackCoordinator
    playback.controller?.flushHistory()
    playback.close()
    playing = nil
  }

  func openFromRemote(_ link: String, at position: TimeInterval? = nil) {
    guard let url = URL(string: link) else { return }
    Task {
      if !open(await resolve(url), at: position) { TVJournal.note("remote", "open: link not understood") }
    }
  }

  func receive(_ text: String) {
    guard text.contains("://"), let url = LiveSearchLink.url(from: text) else { return search(text) }
    Task {
      if !open(await resolve(url)) { search(text) }
    }
  }

  private func search(_ text: String) {
    closePlayer()
    tab = .search
    paths.popToRoot(.search)
    remoteSearch = TVRemoteSearchRequest(id: remoteSearch.id + 1, text: text)
  }

  private func resolve(_ url: URL) async -> URL {
    await coordinator.dependencies.shortLinkService?.resolve(url) ?? url
  }

  private func destination(for url: URL) -> LiveMediaLinkDestination? {
    LiveMediaLinkResolver.destination(
      for: url, serverURL: coordinator.dependencies.serverStore.selectedServer()?.baseURL,
      plugins: coordinator.dependencies.serviceSelection.services.filter(\.isPlugin)
    )
  }

  private func open(_ url: URL, at position: TimeInterval? = nil) -> Bool {
    switch destination(for: url) {
    case let .video(video): start(video, at: position)
    case let .twitch(twitch): start(LiveTwitchPlayback.item(for: twitch), at: position)
    case let .channel(channel): closePlayer(); openChannel(channel)
    case let .playlist(playlist): closePlayer(); push(.playlist(playlist))
    case nil: return false
    }
    return true
  }

  private func start(_ video: LiveVideoItem, at position: TimeInterval? = nil) {
    menuRequest = nil
    guard playing != nil else { return playing = TVPlayback(video, at: position) }
    let playback = coordinator.dependencies.playbackCoordinator
    let isShown = playback.currentVideo?.url == video.url
    playback.open(video, at: position)
    // The same video sent again may be waiting, paused by the phone that took it back.
    if isShown { playback.controller?.resume() }
  }

  func enqueue(_ queued: LiveRemoteQueuedVideo, next: Bool) {
    var video = queued.item
    if let url = URL(string: queued.url), case let .twitch(twitch)? = destination(for: url) {
      video = LiveTwitchPlayback.item(for: twitch)
    }
    let playback = coordinator.dependencies.playbackCoordinator
    guard playing != nil, playback.hasActivePlayback else { return start(video) }
    switch playback.enqueue(video, playNext: next) {
    case .added, .moved, .alreadyQueued:
      if playback.controller?.hasNothingLeft == true, let index = playback.queue.videos.firstIndex(where: { $0.url == video.url }) {
        playback.play(index: index)
      } else {
        remote.announce(next ? String(localized: "Plays next") : String(localized: "Added to the queue"), title: video.title)
      }
    case .alreadyPlaying, .noActivePlayback, .invalidVideo:
      break
    }
  }
}

private extension LivePlayerController {
  var hasNothingLeft: Bool {
    if case .failed = state { return true }
    return state != .playing && duration > 0 && position >= duration - 1
  }
}
