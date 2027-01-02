import Foundation

@MainActor
final class LiveTwitchFollowedModel: ObservableObject {
  @Published private(set) var linked: Bool?
  @Published private(set) var live: [LiveTwitchStream] = []
  @Published private(set) var videos: [LiveTwitchVideo] = []
  @Published private(set) var channels: [LiveTwitchUser] = []
  @Published private(set) var needsRelink = false
  @Published private(set) var failure: String?

  private var generation = 0

  var isEmpty: Bool { live.isEmpty && videos.isEmpty && channels.isEmpty }

  func load(_ account: LiveTwitchAccountServiceProtocol) async {
    generation += 1
    let current = generation
    await Task { await performLoad(account, current) }.value
  }

  private func performLoad(_ account: LiveTwitchAccountServiceProtocol, _ current: Int) async {
    do {
      let status = try await account.account()
      guard current == generation else { return }
      guard status.linked else {
        (linked, live, videos, channels) = (false, [], [], [])
        (needsRelink, failure) = (false, nil)
        return
      }
      linked = true
      if status.isDisconnected {
        (needsRelink, failure) = (true, nil)
        return
      }
      async let lives = Self.read { try await account.followedLive(after: nil).items }
      async let recordings = Self.read { try await account.followedVideos(after: nil).items }
      async let users = Self.read { try await account.followedChannels(after: nil).items }
      let answers = await (live: lives, videos: recordings, channels: users)
      guard current == generation else { return }
      // One refused list leaves the others on screen.
      live = (try? answers.live.get()) ?? live
      videos = (try? answers.videos.get()) ?? videos
      channels = (try? answers.channels.get()) ?? channels
      show(answers.live.failure ?? answers.videos.failure ?? answers.channels.failure)
    } catch {
      guard current == generation else { return }
      show(error)
    }
  }

  private func show(_ error: Error?) {
    needsRelink = error.map { LiveUserError($0) == .twitchRelink } ?? false
    failure = needsRelink ? nil : error.map(LiveTwitchFailure.message(for:))
  }

  private static func read<Value>(_ operation: () async throws -> Value) async -> Result<Value, Error> {
    do {
      return .success(try await operation())
    } catch {
      return .failure(error)
    }
  }
}

private extension Result {
  var failure: Failure? {
    if case let .failure(error) = self { return error }
    return nil
  }
}
