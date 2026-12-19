import SwiftUI

extension LiveSearchView {
  func submitSearch(_ value: String? = nil) {
    let input = value ?? viewModel.query
    if let destination = destination(for: input) { return open(destination) }
    guard let link = LiveSearchLink.shortLink(in: input), let service = coordinator.dependencies.shortLinkService else {
      Task { await viewModel.submit(value) }
      return
    }
    Task {
      let target = await service.resolve(link)
      guard (value ?? viewModel.query) == input else { return }
      if let destination = destination(for: target.absoluteString) {
        open(destination)
      } else {
        await viewModel.submit(value)
      }
    }
  }

  private func destination(for input: String) -> LiveMediaLinkDestination? {
    let serverURL = coordinator.dependencies.serverStore.selectedServer()?.baseURL
    return LiveSearchLink.destination(for: input, serverURL: serverURL, plugins: viewModel.services)
  }

  private func open(_ destination: LiveMediaLinkDestination) {
    viewModel.query = ""
    switch destination {
    case let .video(video):
      coordinator.dependencies.playbackCoordinator.open(video)
    case let .channel(channelURL):
      selectedVideoChannelURL = channelURL
    case let .playlist(playlist):
      selectedPlaylist = playlist
    case let .twitch(link):
      selectedTwitchLink = link
    }
  }
}
