import Foundation

@MainActor
final class LiveTwitchChannelViewModel: ObservableObject {
  enum State {
    case loading
    case loaded(LiveTwitchChannel)
    case notFound
    case failed(String)
  }

  @Published private(set) var state = State.loading
  // Why the channel on screen could not be refreshed.
  @Published private(set) var refreshFailure: String?
  private let login: String
  private let service: LiveTwitchServiceProtocol
  private var generation = 0

  init(login: String, service: LiveTwitchServiceProtocol) {
    self.login = login
    self.service = service
  }

  var title: String? {
    guard case let .loaded(channel) = state else { return nil }
    return channel.user.name
  }

  // In a task of its own, as for the lists: a cancelled pull to refresh would leave the page on its spinner.
  func load() async {
    generation += 1
    let current = generation
    refreshFailure = nil
    if case .loaded = state {} else { state = .loading }
    await Task { await performLoad(current) }.value
  }

  private func performLoad(_ current: Int) async {
    do {
      let channel = try await service.channel(login: login)
      guard current == generation else { return }
      state = .loaded(channel)
    } catch {
      guard current == generation else { return }
      let message = LiveTwitchFailure.message(for: error)
      if LiveUserError(error) == .contentUnavailable {
        state = .notFound
      } else if case .loaded = state {
        refreshFailure = message
      } else {
        state = .failed(message)
      }
    }
  }
}
