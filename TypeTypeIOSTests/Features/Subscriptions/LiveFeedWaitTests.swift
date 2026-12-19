import XCTest
@testable import TypeTypeIOS

@MainActor
final class LiveFeedWaitTests: XCTestCase {
  override func tearDown() {
    URLProtocolStub.reset()
    super.tearDown()
  }

  func testOnlyAWaitThatLastsIsLong() {
    XCTAssertFalse(wait(elapsed: 1_000, remaining: 30_000).isLong)
    XCTAssertFalse(wait(elapsed: 4_000, remaining: 1_000).isLong)
    XCTAssertTrue(wait(elapsed: 3_000, remaining: 20_000).isLong)
    XCTAssertTrue(wait(elapsed: 5_000, remaining: 0).isLong)
    XCTAssertTrue(wait(elapsed: 0, remaining: 0, held: true).isLong)
  }

  func testTheTimeLeftMovesByFiveSeconds() {
    XCTAssertEqual(wait(elapsed: 0, remaining: 21_000).secondsLeft, 25)
    XCTAssertEqual(wait(elapsed: 0, remaining: 0).secondsLeft, 0)
  }

  func testServiceReportsTheProgressAndCanStopWaiting() async throws {
    URLProtocolStub.register { request in
      let url = try XCTUnwrap(request.url)
      let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 202, httpVersion: nil, headerFields: nil))
      return (response, Data("""
      {"code":"subscription_feed_preparing","retryAfterMs":1,
      "progress":{"channels":187,"left":90,"elapsedMs":4000,"remainingMs":20000,"held":false}}
      """.utf8))
    }
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [URLProtocolStub.self]
    let service = LiveSubscriptionsService(apiClient: URLSessionAPIClient(
      serverURLProvider: { URL(string: "https://example.test/api") },
      accessTokenProvider: { "token" },
      session: URLSession(configuration: configuration)
    ))
    var waits: [LiveFeedWait?] = []

    do {
      _ = try await service.feed(nextPage: nil, filter: .all) { wait in
        waits.append(wait)
        if waits.count == 2 { throw CancellationError() }
      }
      XCTFail("The wait goes on")
    } catch is CancellationError {}

    XCTAssertEqual(waits, Array(repeating: wait(elapsed: 4_000, remaining: 20_000), count: 2))
  }

  func testChannelsShowWhileTheFirstFeedIsPrepared() async {
    let service = WaitingSubscriptionsStub()
    let model = LiveSubscriptionsViewModel(service: service)
    let load = Task { await model.reload() }

    await service.untilWaiting()
    for _ in 0..<100 where model.channels.isEmpty { await Task.yield() }

    XCTAssertEqual(model.state, .loading)
    XCTAssertEqual(model.feedWait?.channels, 187)
    XCTAssertEqual(model.channels.count, 1)
    XCTAssertTrue(model.isUsable)

    service.finish()
    await load.value
    XCTAssertEqual(model.state, .loaded)
    XCTAssertNil(model.feedWait)
  }

  func testLeavingDuringTheWaitAsksAgainOnReturn() async {
    let service = WaitingSubscriptionsStub()
    let model = LiveSubscriptionsViewModel(service: service)
    let load = Task { await model.prepare() }
    await service.untilWaiting()

    load.cancel()
    service.finish()
    await load.value
    XCTAssertEqual(model.state, .idle)

    await model.prepare()
    XCTAssertEqual(model.state, .loaded)
  }

  func testAnotherGroupReplacesTheOneStillWaiting() async {
    let service = WaitingSubscriptionsStub()
    let model = LiveSubscriptionsViewModel(service: service)
    let load = Task { await model.reload() }
    await service.untilWaiting()

    await model.selectFilter(.ungrouped)
    XCTAssertEqual(model.videos.map(\.id), ["ungrouped"])

    service.finish()
    await load.value
    XCTAssertEqual(model.videos.map(\.id), ["ungrouped"])
    XCTAssertEqual(model.state, .loaded)
  }

  private func wait(elapsed: Int64, remaining: Int64, held: Bool = false) -> LiveFeedWait {
    LiveFeedWait(channels: 187, elapsedMilliseconds: elapsed, remainingMilliseconds: remaining, held: held)
  }
}

@MainActor
private final class WaitingSubscriptionsStub: LiveSubscriptionsServiceProtocol {
  private var isFinished = false
  private var isWaiting = false

  func untilWaiting() async { while !isWaiting { await Task.yield() } }
  func finish() { isFinished = true }

  func subscriptions() async throws -> [LiveSubscription] {
    [LiveSubscription(channelURL: "https://channel.test/1", name: "TypeType", avatarURL: "", subscribedAt: 1)]
  }

  func feed(nextPage: String?, filter: LiveSubscriptionFilter,
            onWait: (LiveFeedWait?) async throws -> Void) async throws -> LiveSubscriptionFeedPage {
    if filter == .all {
      try await onWait(LiveFeedWait(channels: 187, elapsedMilliseconds: 4_000, remainingMilliseconds: 20_000, held: false))
      isWaiting = true
      while !isFinished { await Task.yield() }
      try Task.checkCancellation()
    }
    let id = filter == .all ? "all" : "ungrouped"
    return LiveSubscriptionFeedPage(videos: [LiveVideoItemFixture.make(id: id, url: "https://video.test/\(id)")], nextPage: nil)
  }

  func subscribe(channelURL: String, name: String, avatarURL: String) async throws -> LiveSubscription {
    LiveSubscription(channelURL: channelURL, name: name, avatarURL: avatarURL, subscribedAt: 0)
  }

  func unsubscribe(channelURL: String) async throws {}
}
