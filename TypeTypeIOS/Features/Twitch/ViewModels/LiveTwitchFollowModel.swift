import Foundation

@MainActor
final class LiveTwitchFollowModel: ObservableObject {
  @Published private(set) var linked: Bool?
  @Published private(set) var state: LiveTwitchFollowState?
  @Published private(set) var pending = false
  @Published private(set) var failed = false
  @Published private(set) var lookupFailed = false
  @Published private(set) var needsRelink = false
  @Published private(set) var checking = false

  private var login: String?
  private var generation = 0

  var subscription: LiveTwitchSubscription? { state?.subscription }

  // The lookup runs in a task of its own: a page that is rebuilt or refreshed cancels its task, and the button would
  // be left without any state.
  func load(login: String, account: LiveTwitchAccountServiceProtocol) async {
    if login != self.login { forget() }
    self.login = login
    generation += 1
    let current = generation
    checking = true
    await Task { await lookUp(login: login, account: account, current: current) }.value
  }

  func toggle(login: String, account: LiveTwitchAccountServiceProtocol) async {
    guard let state, !pending else { return }
    pending = true
    defer { pending = false }
    let result: Result<LiveTwitchFollowState, Error>
    do {
      result = .success(try await account.setFollow(login: login, following: !state.following))
    } catch {
      result = .failure(error)
    }
    guard login == self.login else { return }
    switch result {
    case let .success(state):
      // A lookup started before the change would bring the previous state back.
      generation += 1
      checking = false
      self.state = state
      failed = false
    case let .failure(error):
      needsRelink = LiveUserError(error) == .twitchRelink
      failed = !needsRelink
    }
  }

  private func lookUp(login: String, account: LiveTwitchAccountServiceProtocol, current: Int) async {
    do {
      let status = try await account.account()
      let follow = status.linked ? try await account.follow(login: login) : nil
      guard current == generation else { return }
      linked = status.linked
      state = follow
      lookupFailed = false
      needsRelink = false
      failed = false
    } catch {
      guard current == generation else { return }
      needsRelink = LiveUserError(error) == .twitchRelink
      lookupFailed = state == nil
    }
    checking = false
  }

  private func forget() {
    linked = nil
    state = nil
    failed = false
    lookupFailed = false
    needsRelink = false
  }
}
