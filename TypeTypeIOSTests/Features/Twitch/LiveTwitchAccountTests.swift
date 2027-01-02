import XCTest
@testable import TypeTypeIOS

final class LiveTwitchAccountServiceTests: XCTestCase {
  func testExplainsARefusedMessageAndASpentFreeVote() async {
    let refused = LiveTwitchAccountService(apiClient: FailingClient(error: .statusCode(400, "chat_rejected", code: "msg_slowmode")))
    let failed = LiveTwitchAccountService(apiClient: FailingClient(error: .statusCode(502, "upstream", code: nil)))
    let spent = LiveTwitchAccountService(apiClient: FailingClient(error: .statusCode(400, "vote failed", code: "TOKENS_REQUIRED")))

    let refusal: LiveTwitchChatSendResult = await refused.send("hi", login: "blender_org")
    let failure: LiveTwitchChatSendResult = await failed.send("hi", login: "blender_org")
    let vote: LiveTwitchVoteResult = await spent.vote(pollID: "p", choiceID: "c")
    XCTAssertEqual(refusal, LiveTwitchChatSendResult.rejected(reason: "msg_slowmode"))
    XCTAssertEqual(failure, LiveTwitchChatSendResult.failed)
    XCTAssertEqual(vote, LiveTwitchVoteResult.freeVoteSpent)
  }
}

@MainActor
final class LiveTwitchLinkViewModelTests: XCTestCase {
  func testShowsTheCodeSlowsDownWhenAskedAndEndsLinked() async throws {
    let service = LinkService(polls: [.pending, .slowDown, .ok])
    var pauses: [Duration] = []
    let model = LiveTwitchLinkViewModel(service: service) { pauses.append($0) }

    model.start()
    for _ in 0..<50 where !model.isLinked { await Task.yield() }

    XCTAssertTrue(model.isLinked)
    XCTAssertNil(model.device)
    XCTAssertEqual(model.status?.name, "Viewer")
    XCTAssertEqual(pauses, [.seconds(5), .seconds(5), .seconds(10)])
  }

  func testSubscriptionLabelsMatchTheWeb() {
    let long = LiveTwitchSubscription(tier: "2000", prime: false, months: 14, streak: 3)
    let prime = LiveTwitchSubscription(tier: "1000", prime: true, months: 1, streak: 1)
    XCTAssertEqual(LiveTwitchChatText.subscription(long), "Subscribed · 14 months")
    XCTAssertEqual(LiveTwitchChatText.subscriptionDetails(long), ["3-month streak", "Tier 2"])
    XCTAssertEqual(LiveTwitchChatText.subscription(prime), "Subscribed · 1 month")
    XCTAssertEqual(LiveTwitchChatText.subscriptionDetails(prime), ["Prime"])
  }
}

private final class FailingClient: APIClient, @unchecked Sendable {
  let error: NetworkError

  init(error: NetworkError) {
    self.error = error
  }

  func request<T: Decodable>(_ endpoint: APIEndpoint, as type: T.Type) async throws -> T { throw error }
  func request(_ endpoint: APIEndpoint) async throws { throw error }
  func requestData(_ endpoint: APIEndpoint) async throws -> Data { throw error }
}

@MainActor
final class LiveTwitchChannelViewModelTests: XCTestCase {
  func testACancelledPageStillLoadsTheChannel() async {
    let client = ChannelClient()
    let model = LiveTwitchChannelViewModel(login: "artist", service: LiveTwitchService(apiClient: client))

    let page = Task { await model.load() }
    page.cancel()
    await page.value

    XCTAssertEqual(model.title, "Artist")
  }

  func testAFailedRefreshKeepsTheChannelAndSaysWhy() async {
    let client = ChannelClient()
    let model = LiveTwitchChannelViewModel(login: "artist", service: LiveTwitchService(apiClient: client))
    await model.load()
    client.fails = true

    await model.load()
    XCTAssertEqual(model.title, "Artist")
    XCTAssertNotNil(model.refreshFailure)

    client.fails = false
    await model.load()
    XCTAssertNil(model.refreshFailure)
  }

  func testReadingTheFollowStateRetriesAPassingFailure() async {
    let client = ChannelClient()
    _ = try? await LiveTwitchAccountService(apiClient: client).follow(login: "artist")

    XCTAssertEqual(client.endpoint?.method, .get)
    XCTAssertEqual(client.endpoint?.retriesTransientFailures, true)
  }
}

private final class ChannelClient: APIClient, @unchecked Sendable {
  var fails = false
  private(set) var endpoint: APIEndpoint?

  func request<T: Decodable>(_ endpoint: APIEndpoint, as type: T.Type) async throws -> T {
    self.endpoint = endpoint
    try await Task.sleep(for: .milliseconds(20))
    if fails { throw NetworkError.statusCode(503, nil) }
    let body = #"{"id":"1","login":"artist","displayName":"Artist","avatarUrl":"","followers":3,"partner":false}"#
    return try JSONDecoder().decode(T.self, from: Data(body.utf8))
  }

  func request(_ endpoint: APIEndpoint) async throws {}
  func requestData(_ endpoint: APIEndpoint) async throws -> Data { Data() }
}

@MainActor
final class LiveTwitchFollowModelTests: XCTestCase {
  func testAFailedFollowLookupOffersARetryThatCanSucceed() async throws {
    let service = LinkService(polls: [], linked: true)
    let model = LiveTwitchFollowModel()

    await model.load(login: "artist", account: service)
    XCTAssertTrue(model.lookupFailed)
    XCTAssertNil(model.state)

    service.followAnswer = try JSONDecoder().decode(LiveTwitchFollowState.self, from: Data(#"{"channelId":"1","following":true}"#.utf8))
    await model.load(login: "artist", account: service)
    XCTAssertFalse(model.lookupFailed)
    XCTAssertEqual(model.state?.following, true)
  }

  func testAFailedAccountLookupAlsoOffersARetry() async throws {
    let service = LinkService(polls: [], linked: true)
    service.accountError = NetworkError.statusCode(503, nil)
    let model = LiveTwitchFollowModel()

    await model.load(login: "artist", account: service)
    XCTAssertTrue(model.lookupFailed)
    XCTAssertFalse(model.checking)

    service.accountError = nil
    service.followAnswer = try Self.following()
    await model.load(login: "artist", account: service)
    XCTAssertEqual(model.state?.following, true)
  }

  func testARejectedTwitchAccountAsksForALinkInsteadOfARetry() async {
    let service = LinkService(polls: [], linked: true)
    service.accountError = NetworkError.statusCode(401, nil, code: "twitch_token_rejected")
    let model = LiveTwitchFollowModel()

    await model.load(login: "artist", account: service)

    XCTAssertTrue(model.needsRelink)
  }

  func testACancelledPageStillLearnsTheFollowState() async throws {
    let service = LinkService(polls: [], linked: true)
    service.followAnswer = try Self.following()
    service.delay = .milliseconds(100)
    let model = LiveTwitchFollowModel()

    let page = Task { await model.load(login: "artist", account: service) }
    page.cancel()
    await page.value

    XCTAssertEqual(model.state?.following, true)
    XCTAssertFalse(model.checking)
  }

  func testAFailedRefreshKeepsTheStateButAnotherChannelForgetsIt() async throws {
    let service = LinkService(polls: [], linked: true)
    service.followAnswer = try Self.following()
    let model = LiveTwitchFollowModel()
    await model.load(login: "artist", account: service)
    service.followAnswer = nil

    await model.load(login: "artist", account: service)
    XCTAssertEqual(model.state?.following, true)

    await model.load(login: "other", account: service)
    XCTAssertNil(model.state)
    XCTAssertTrue(model.lookupFailed)
  }

  func testTheFollowedListsSayWhyTheyAreMissing() async {
    let service = LinkService(polls: [], linked: true)
    let model = LiveTwitchFollowedModel()
    service.accountError = NetworkError.statusCode(503, nil)

    await model.load(service)

    XCTAssertNotNil(model.failure)
    XCTAssertNil(model.linked)
  }

  func testADisconnectedAccountAsksForALinkAndReadsNothingElse() async throws {
    let service = LinkService(polls: [.ok], linked: true)
    service.needsReconnect = true
    let followed = LiveTwitchFollowedModel()
    await followed.load(service)
    XCTAssertEqual(followed.linked, true)
    XCTAssertTrue(followed.needsRelink)
    XCTAssertNil(followed.failure)
    XCTAssertEqual(service.listReads, 0)

    let link = LiveTwitchLinkViewModel(service: service) { _ in }
    await link.refresh()
    XCTAssertTrue(link.isLinked && link.isDisconnected)
    link.start()
    for _ in 0..<50 where link.isDisconnected { await Task.yield() }
    XCTAssertTrue(link.isLinked)
    XCTAssertFalse(link.isDisconnected)

    service.needsReconnect = nil
    await followed.load(service)
    XCTAssertFalse(followed.needsRelink)
    XCTAssertEqual(service.listReads, 3)
  }

  func testAServerThatSaysNothingAboutTheLinkKeepsItConnected() throws {
    let read = { (json: String) in try JSONDecoder().decode(LiveTwitchAccountStatus.self, from: Data(json.utf8)) }
    XCTAssertFalse(try read(#"{"linked":true,"login":"viewer"}"#).isDisconnected)
    XCTAssertFalse(try read(#"{"linked":true,"login":"viewer","needsReconnect":false}"#).isDisconnected)
    XCTAssertTrue(try read(#"{"linked":true,"login":"viewer","needsReconnect":true}"#).isDisconnected)
  }

  private static func following() throws -> LiveTwitchFollowState {
    try JSONDecoder().decode(LiveTwitchFollowState.self, from: Data(#"{"channelId":"1","following":true}"#.utf8))
  }
}

private final class LinkService: LiveTwitchAccountServiceProtocol, @unchecked Sendable {
  private var polls: [LiveTwitchDevicePoll.Status]
  private let linked: Bool
  var followAnswer: LiveTwitchFollowState?
  var accountError: Error?
  var needsReconnect: Bool?
  private let reads = NSLock()
  private var readCount = 0
  var listReads: Int { reads.withLock { readCount } }
  var delay: Duration = .zero

  init(polls: [LiveTwitchDevicePoll.Status], linked: Bool = false) {
    self.polls = polls
    self.linked = linked
  }

  func account() async throws -> LiveTwitchAccountStatus {
    try await Task.sleep(for: delay)
    if let accountError { throw accountError }
    return LiveTwitchAccountStatus(linked: linked, login: nil, displayName: nil, avatarURL: nil, needsReconnect: needsReconnect)
  }
  func startLink() async throws -> LiveTwitchDeviceCode {
    LiveTwitchDeviceCode(deviceCode: "device", userCode: "ABCD-EFGH", verificationURI: "https://www.twitch.tv/activate", interval: 5, expiresIn: 600)
  }
  func pollLink(deviceCode: String) async throws -> LiveTwitchDevicePoll {
    let status = polls.removeFirst()
    let account = status == .ok ? LiveTwitchAccountStatus(linked: true, login: "viewer", displayName: "Viewer", avatarURL: nil) : nil
    return LiveTwitchDevicePoll(status: status, account: account)
  }
  func unlink() async throws {}
  private func unread<Item>() throws -> LiveTwitchPage<Item> {
    reads.withLock { readCount += 1 }
    throw CancellationError()
  }
  func followedLive(after: String?) async throws -> LiveTwitchPage<LiveTwitchStream> { try unread() }
  func followedVideos(after: String?) async throws -> LiveTwitchPage<LiveTwitchVideo> { try unread() }
  func followedChannels(after: String?) async throws -> LiveTwitchPage<LiveTwitchUser> { try unread() }
  func follow(login: String) async throws -> LiveTwitchFollowState {
    guard let followAnswer else { throw URLError(.timedOut) }
    return followAnswer
  }
  func setFollow(login: String, following: Bool) async throws -> LiveTwitchFollowState { throw CancellationError() }
  func userEmotes(login: String) async throws -> LiveTwitchUserEmotes { throw CancellationError() }
  func chatAssets(login: String?) async throws -> LiveTwitchChatAssets { .empty }
  func highlights(login: String) async throws -> LiveTwitchChatHighlights { throw CancellationError() }
  func send(_ message: String, login: String) async -> LiveTwitchChatSendResult { .failed }
  func vote(pollID: String, choiceID: String) async -> LiveTwitchVoteResult { .failed }
  func videoComments(id: String, request: LiveTwitchVodChatWindow.Request) async throws -> LiveTwitchPage<LiveTwitchVideoComment> {
    throw CancellationError()
  }
}
