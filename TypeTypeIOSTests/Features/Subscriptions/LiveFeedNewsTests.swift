import XCTest
@testable import TypeTypeIOS

@MainActor
final class LiveFeedNewsTests: XCTestCase {
  func testNewVideosWaitUntilTheyAreAskedFor() async {
    let service = FeedNewsStub(pages: [page(["b", "a"]), page(["d", "c", "b", "a"], next: "fresh")])
    let model = makeModel(service)
    await model.prepare()
    model.isAtTop = false
    await model.checkForNews()
    XCTAssertEqual(model.videos.map(\.id), ["b", "a"])
    XCTAssertEqual(model.visibleNews.map(\.id), ["d", "c"])
    XCTAssertEqual(model.news?.hasMore, false)
    model.showNews()
    XCTAssertNil(model.news)
    XCTAssertEqual(model.videos.map(\.id), ["d", "c", "b", "a"])
    await model.loadMore()
    XCTAssertEqual(service.cursors.last, "fresh")
  }

  func testAListJustOpenedAtItsTopTakesThemAtOnce() async {
    let model = makeModel(FeedNewsStub(pages: [page(["a"]), page(["b", "a"])]))
    await model.prepare()
    await model.checkForNews()
    XCTAssertNil(model.news)
    XCTAssertEqual(model.videos.map(\.id), ["b", "a"])
  }

  func testOlderVideosThatMovedUpAreNotNews() throws {
    let shown = [video("c"), video("b"), video("a")]
    XCTAssertNil(LiveFeedNews(newest: page(["c", "a", "older"]), shown: shown))
    let all = try XCTUnwrap(LiveFeedNews(newest: page(["f", "e"], next: "2"), shown: shown))
    XCTAssertTrue(all.hasMore)
    XCTAssertEqual(all.videos.map(\.id), ["f", "e"])
  }

  func testChecksCloselyWhileTheServerReadsTheChannelsAgain() async throws {
    let service = FeedNewsStub(pages: [
      page(["a"], refreshing: true), page(["a"], refreshing: true), page(["b", "a"]),
    ])
    let model = makeModel(service, timing: .init(whileRefreshing: .milliseconds(1), whenSettled: .seconds(60)))
    await model.prepare()
    model.isAtTop = false
    let watch = Task { await model.watchForNews() }
    for _ in 0..<1_000 where model.news == nil { try await Task.sleep(for: .milliseconds(2)) }
    watch.cancel()
    XCTAssertEqual(model.visibleNews.map(\.id), ["b"])
    XCTAssertEqual(service.cursors.count, 3)
  }

  func testHidingAGroupFromAllReloadsTheFeed() async throws {
    let service = FeedNewsStub(pages: [page(["b", "a"]), page(["a"])])
    let model = makeModel(service)
    await model.prepare()
    let group = try XCTUnwrap(model.groups.first)
    await model.setGroup(group, hiddenFromAll: true)
    XCTAssertEqual(service.hidden, ["g": true])
    XCTAssertEqual(model.videos.map(\.id), ["a"])
  }

  func testGroupWithoutTheFlagIsReadAsAnOldServer() throws {
    let old = #"{"id":"g","name":"Daily","channelCount":1,"createdAt":1,"updatedAt":1}"#
    XCTAssertNil(try JSONDecoder().decode(LiveSubscriptionGroup.self, from: Data(old.utf8)).hiddenFromAll)
    let recent = #"{"id":"g","name":"Daily","channelCount":1,"hiddenFromAll":true,"createdAt":1,"updatedAt":1}"#
    XCTAssertEqual(try JSONDecoder().decode(LiveSubscriptionGroup.self, from: Data(recent.utf8)).hiddenFromAll, true)
  }

  private func makeModel(
    _ service: FeedNewsStub, timing: LiveSubscriptionsViewModel.NewsTiming = .init()
  ) -> LiveSubscriptionsViewModel {
    LiveSubscriptionsViewModel(service: service, newsTiming: timing)
  }

  private func page(_ ids: [String], next: String? = nil, refreshing: Bool = false) -> LiveSubscriptionFeedPage {
    LiveSubscriptionFeedPage(videos: ids.map(video), nextPage: next, refreshing: refreshing)
  }

  private func video(_ id: String) -> LiveVideoItem {
    LiveVideoItemFixture.make(id: id, url: "https://video.test/\(id)")
  }
}

@MainActor
private final class FeedNewsStub: LiveSubscriptionsServiceProtocol {
  private var pages: [LiveSubscriptionFeedPage]
  private(set) var cursors: [String?] = []
  private(set) var hidden: [String: Bool] = [:]

  init(pages: [LiveSubscriptionFeedPage]) {
    self.pages = pages
  }

  func subscriptions() async throws -> [LiveSubscription] { [] }

  func groups() async throws -> [LiveSubscriptionGroup] {
    [LiveSubscriptionGroup(id: "g", name: "Daily", channelCount: 1, createdAt: 1, updatedAt: 1, hiddenFromAll: hidden["g"] ?? false)]
  }

  func setGroup(id: String, hiddenFromAll: Bool) async throws { hidden[id] = hiddenFromAll }

  func feed(nextPage: String?, filter: LiveSubscriptionFilter) async throws -> LiveSubscriptionFeedPage {
    cursors.append(nextPage)
    return pages.isEmpty ? LiveSubscriptionFeedPage(videos: [], nextPage: nil) : pages.removeFirst()
  }

  func subscribe(channelURL: String, name: String, avatarURL: String) async throws -> LiveSubscription {
    LiveSubscription(channelURL: channelURL, name: name, avatarURL: avatarURL, subscribedAt: 0)
  }

  func unsubscribe(channelURL: String) async throws {}
}
