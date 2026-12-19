import SwiftUI

struct TVRemoteSearchRequest: Equatable {
  var id = 0
  var text = ""
}

private struct TVRemoteSearchKey: EnvironmentKey {
  static let defaultValue = TVRemoteSearchRequest()
}

private struct TVRemoteKey: EnvironmentKey {
  static let defaultValue: TVRemoteReceiver? = nil
}

extension EnvironmentValues {
  var tvRemoteSearch: TVRemoteSearchRequest {
    get { self[TVRemoteSearchKey.self] }
    set { self[TVRemoteSearchKey.self] = newValue }
  }

  var tvRemote: TVRemoteReceiver? {
    get { self[TVRemoteKey.self] }
    set { self[TVRemoteKey.self] = newValue }
  }
}

extension TVShellView {
  var remoteScreen: LiveRemoteScreen {
    if screensaver { return .screensaver }
    if playing != nil { return .player }
    switch tab {
    case .search: return paths.isEmpty(.search) ? .search : .browse
    case .settings: return .settings
    case .home: return paths.isEmpty(.home) ? .home : .browse
    case .subscriptions, .twitch, .library: return .browse
    }
  }

  func handleRemote(_ command: LiveRemoteCommand) {
    if screensaver {
      screensaver = false
      if case .wake = command { return }
    }
    switch command {
    case .play:
      remote.controller?.resume()
      remote.player?.touch()
    case .pause:
      remote.controller?.pause()
      remote.player?.showControls()
    case .wake:
      break
    case let .seek(position):
      remote.controller?.seek(to: TimeInterval(position) / 1_000)
      remote.player?.touch()
    case let .skip(milliseconds):
      remote.player?.seek(by: TimeInterval(milliseconds) / 1_000)
    case let .open(url):
      openFromRemote(url)
    case let .key(key):
      press(key)
    case let .text(text):
      closePlayer()
      tab = .search
      paths.popToRoot(.search)
      remoteSearch = TVRemoteSearchRequest(id: remoteSearch.id + 1, text: text)
    case let .rename(name):
      remote.rename(name)
    }
  }

  private func press(_ key: LiveRemoteKey) {
    switch key {
    case .volumeUp: return remote.changeVolume(by: 1)
    case .volumeDown: return remote.changeVolume(by: -1)
    case .mute: return remote.toggleMute()
    case .home:
      closePlayer()
      menuRequest = nil
      tab = .home
      return
    case .back:
      return goBack()
    case .up, .down, .left, .right, .ok:
      break
    }
    guard let session = remote.player else {
      return TVJournal.note("remote", "\(key) ignored outside the player")
    }
    switch key {
    case .left: session.seek(by: -10)
    case .right: session.seek(by: 10)
    case .ok: session.togglePlay()
    default: session.showControls()
    }
  }

  private func goBack() {
    if let session = remote.player {
      if !session.back() { closePlayer() }
      return
    }
    if menuRequest != nil { return menuRequest = nil }
    if !paths.isEmpty(tab) { paths.pop(tab) }
  }

  private func closePlayer() {
    guard playing != nil else { return }
    let playback = coordinator.dependencies.playbackCoordinator
    playback.controller?.flushHistory()
    playback.close()
    playing = nil
  }

  private func openFromRemote(_ link: String) {
    guard let url = URL(string: link) else { return }
    Task { openFromRemote(await coordinator.dependencies.shortLinkService?.resolve(url) ?? url) }
  }

  private func openFromRemote(_ url: URL) {
    switch LiveMediaLinkResolver.destination(
      for: url, serverURL: coordinator.dependencies.serverStore.selectedServer()?.baseURL,
      plugins: coordinator.dependencies.serviceSelection.services.filter(\.isPlugin)
    ) {
    case let .video(video): playing = video
    case let .twitch(twitch): playing = LiveTwitchPlayback.item(for: twitch)
    case let .channel(channel): closePlayer(); openChannel(channel)
    case let .playlist(playlist): closePlayer(); push(.playlist(playlist))
    case nil: TVJournal.note("remote", "open: link not understood")
    }
  }
}
