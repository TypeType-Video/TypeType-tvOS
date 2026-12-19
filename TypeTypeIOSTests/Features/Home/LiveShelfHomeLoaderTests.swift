import XCTest
@testable import TypeTypeIOS

final class LiveShelfHomeLoaderTests: XCTestCase {
  func testFeaturesRecommendationsAndBuildsTheRows() async throws {
    let recommended = (1...6).map { Self.video("r\($0)", described: $0 != 2) }
    let loader = LiveShelfHomeLoader(sources: .init(
      recommendations: { .items(recommended) },
      history: { [LiveHistoryItem(id: "h", url: "https://example.test/h", title: "Half", duration: 600, progress: 300, watchedAt: 5)] },
      subscriptionFeed: { [Self.video("s1"), Self.video("short", short: true)] },
      trending: { $0 == 0 ? [Self.video("t1")] : $0 == 5 ? [Self.video("b1")] : [] },
      watchLater: { [] },
      favorites: { [Self.video("f1")] }
    ))
    let home = try await loader.load()
    XCTAssertEqual(home.featured.map(\.id), ["r1", "r3", "r4", "r5"])
    XCTAssertEqual(home.shelves.map(\.id), ["continue", "recommended", "subscriptions", "trending", "trending-bilibili", "favorites"])
    XCTAssertEqual(home.shelves[1].videos.map(\.id), ["r2", "r6"])
    XCTAssertEqual(home.shelves[2].videos.map(\.id), ["s1"])
    XCTAssertEqual(home.shelves[0].progress["https://example.test/h"], 0.5)
  }

  func testAddsUnreadNotificationsAndShortsAndHonoursTheHiddenRows() async throws {
    var sources = LiveShelfHomeLoader.Sources(
      recommendations: { .items([Self.video("r1"), Self.video("r2")]) },
      history: { [LiveHistoryItem(id: "h", url: "https://example.test/h", title: "Half", duration: 600, progress: 300, watchedAt: 5)] },
      subscriptionFeed: { [] },
      trending: { $0 == 0 ? [Self.video("t1")] : [] },
      watchLater: { [] },
      favorites: { [] }
    )
    sources.shorts = { [Self.video("s1", short: true)] }
    sources.notifications = { [Self.video("n1")] }
    let shown = try await LiveShelfHomeLoader(sources: sources).load()
    XCTAssertEqual(shown.shelves.map(\.id), ["notifications", "continue", "trending", "shorts"])
    XCTAssertEqual(shown.shelves.last?.videos.map(\.id), ["s1"])

    var hidden = LiveSettings()
    hidden.hideContinueWatching = true
    hidden.hideHomeRecommendations = true
    hidden.hideShorts = true
    sources.settings = { hidden }
    let trimmed = try await LiveShelfHomeLoader(sources: sources).load()
    XCTAssertEqual(trimmed.shelves.map(\.id), ["notifications", "trending"])
    XCTAssertEqual(trimmed.featured.map(\.id), ["t1"])
  }

  func testFallsBackToTrendingWithoutRecommendations() async throws {
    let loader = LiveShelfHomeLoader(sources: .init(
      recommendations: { .items([]) },
      history: { throw NetworkError.transport },
      subscriptionFeed: { throw NetworkError.transport },
      trending: { $0 == 0 ? [Self.video("t1"), Self.video("t2")] : [] },
      watchLater: { throw NetworkError.transport },
      favorites: { throw NetworkError.transport }
    ))
    let home = try await loader.load()
    XCTAssertEqual(home.featured.map(\.id), ["t1", "t2"])
    XCTAssertEqual(home.shelves.map(\.id), ["trending"])
  }

  func testPluginsFillTheirOwnRowAndHiddenServicesLeaveTheHome() async throws {
    var plugin = VideoService.service(for: 1000)
    plugin = VideoService(id: 1000, name: "PeerTube", assetName: nil, systemImage: plugin.systemImage)
    let shownPlugin = plugin
    var sources = LiveShelfHomeLoader.Sources(
      recommendations: { .items([Self.video("r1"), Self.video("r2")]) },
      history: { [] },
      subscriptionFeed: { [] },
      trending: { [Self.video("t\($0)")] },
      watchLater: { [] },
      favorites: { [] }
    )
    sources.services = { LiveShelfHomeLoader.builtIns + [shownPlugin] }
    let all = try await LiveShelfHomeLoader(sources: sources).load()
    XCTAssertEqual(all.shelves.map(\.id), ["trending", "trending-bilibili", "trending-niconico", "trending-peertube"])
    XCTAssertEqual(all.shelves.last?.videos.map(\.id), ["t1000"])

    sources.services = { [shownPlugin] }
    let alone = try await LiveShelfHomeLoader(sources: sources).load()
    XCTAssertEqual(alone.featured.map(\.id), ["t1000"])
    XCTAssertEqual(alone.shelves.map(\.id), ["trending-peertube"])
  }

  func testFailsOnlyWhenEveryMainSourceFails() async {
    let loader = LiveShelfHomeLoader(sources: .init(
      recommendations: { throw NetworkError.statusCode(502, nil) },
      history: { throw NetworkError.transport },
      subscriptionFeed: { throw NetworkError.transport },
      trending: { _ in throw NetworkError.transport },
      watchLater: { [Self.video("w1")] },
      favorites: { [] }
    ))
    do {
      _ = try await loader.load()
      XCTFail("expected a failure")
    } catch {
      XCTAssertNotNil(error as? NetworkError)
    }
  }

  func testVideosPickedWhileThePageIsBuiltNeverShow() async throws {
    var sources = LiveShelfHomeLoader.Sources(
      recommendations: { HomeRecommendationsPage(items: [Self.video("any")], nextCursor: nil, hasMore: false, preparing: true) },
      history: { [] }, subscriptionFeed: { [Self.video("s1")] }, trending: { $0 == 0 ? [Self.video("t1")] : [] },
      watchLater: { [] }, favorites: { [] }
    )
    let home = try await LiveShelfHomeLoader(sources: sources).load()
    XCTAssertTrue(home.isPreparing)
    XCTAssertEqual(home.featured.map(\.id), ["s1"])
    XCTAssertEqual(home.shelves.map(\.id), ["recommended", "subscriptions", "trending"])
    XCTAssertEqual(home.shelves[0].videos, [])
    sources.subscriptionFeed = { [] }
    let alone = try await LiveShelfHomeLoader(sources: sources).load()
    XCTAssertEqual(alone.featured.map(\.id), ["t1"])
  }

  func testStartedVideosStayOutOfTheRecommendations() async throws {
    let rows = [
      HomeRecommendationRow(id: "c", title: "Continue", reason: "continue", videoURLs: [Self.video("started").url]),
      HomeRecommendationRow(id: "t", title: "Jazz", reason: "topic", videoURLs: [Self.video("new").url]),
    ]
    let home = try await LiveShelfHomeLoader(sources: LiveShelfHomeLoader.Sources(
      recommendations: {
        HomeRecommendationsPage(items: [Self.video("started"), Self.video("new")], nextCursor: nil, hasMore: false, rows: rows)
      },
      history: { [] }, subscriptionFeed: { [] }, trending: { _ in [] }, watchLater: { [] }, favorites: { [] },
      settings: { var settings = LiveSettings(); settings.hideContinueWatching = true; return settings }
    )).load()
    XCTAssertEqual(home.featured.map(\.id), ["new"])
    XCTAssertEqual(home.shelves.map(\.id), [])
  }

  @MainActor
  func testThePreparedPageComesByItself() async {
    var loads = 0
    var checks = 0
    let model = LiveShelfHomeViewModel(
      recommendationsAreReady: { checks += 1; return checks == 2 }, preparingRetry: .milliseconds(1)
    ) {
      loads += 1
      return LiveShelfHome(featured: [Self.video("a")], shelves: [], isPreparing: loads == 1)
    }
    await model.reload()
    await model.preparingTask?.value
    XCTAssertEqual(loads, 2)
    XCTAssertEqual(model.state, .loaded(LiveShelfHome(featured: [Self.video("a")], shelves: [])))
  }

  @MainActor
  func testViewModelShowsFailureThenRetries() async {
    var attempts = 0
    let model = LiveShelfHomeViewModel {
      attempts += 1
      if attempts == 1 { throw NetworkError.transport }
      return LiveShelfHome(featured: [Self.video("a")], shelves: [])
    }
    await model.loadIfNeeded()
    guard case .failed = model.state else { return XCTFail("expected a failure") }
    await model.reload()
    XCTAssertEqual(model.state, .loaded(LiveShelfHome(featured: [Self.video("a")], shelves: [])))
  }

  private static func video(_ id: String, described: Bool = true, short: Bool = false) -> LiveVideoItem {
    let base = LiveVideoItemFixture.make(id: id, url: "https://example.test/\(id)", isShort: short)
    guard !described else { return base }
    return LiveVideoItem(
      id: base.id, title: base.title, url: base.url, thumbnailURL: base.thumbnailURL,
      uploaderName: base.uploaderName, uploaderURL: base.uploaderURL, uploaderAvatarURL: base.uploaderAvatarURL,
      duration: base.duration, viewCount: base.viewCount, uploadDate: base.uploadDate, uploaded: base.uploaded,
      streamType: base.streamType, isShortFormContent: base.isShortFormContent, uploaderVerified: base.uploaderVerified,
      shortDescription: nil, publishedAt: base.publishedAt, isLive: base.isLive, isPostLive: base.isPostLive,
      isLiveContent: base.isLiveContent, requiresMembership: base.requiresMembership
    )
  }
}

extension HomeRecommendationsPage {
  static func items(_ videos: [LiveVideoItem]) -> HomeRecommendationsPage {
    HomeRecommendationsPage(items: videos, nextCursor: nil, hasMore: false)
  }
}
