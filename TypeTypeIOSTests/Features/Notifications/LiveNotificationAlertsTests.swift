import XCTest
@testable import TypeTypeIOS

@MainActor
final class LiveNotificationAlertsTests: XCTestCase {
  private let service = AlertServiceStub()
  private let poster = PosterSpy()
  private var account: String? = "server:user"
  private var clock = Date(timeIntervalSince1970: 1_000_000)
  private var defaults = UserDefaults()
  private let suite = "LiveNotificationAlertsTests"

  override func setUpWithError() throws {
    defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defaults.removePersistentDomain(forName: suite)
  }

  override func tearDown() {
    defaults.removePersistentDomain(forName: suite)
  }

  func testTheFirstCheckOnlyLearnsWhatIsAlreadyThere() async throws {
    service.items = [("a", -60, false), ("b", -30, false)]
    let alerts = makeAlerts()
    XCTAssertTrue(alerts.needsBaseline)

    let count = await alerts.check(inForeground: true)

    XCTAssertEqual(count, 2)
    XCTAssertEqual(poster.posted, [])
    XCTAssertFalse(alerts.needsBaseline)
  }

  func testANewLiveAlertsOnceEvenWhenAnotherItemIsDatedLater() async throws {
    service.items = [("premiere", 3_600, false)]
    let alerts = makeAlerts()
    _ = await alerts.check(inForeground: true)

    service.items = [("premiere", 3_600, false), ("live", 10, false)]
    _ = await alerts.check(inForeground: true)
    _ = await alerts.check(inForeground: false)

    XCTAssertEqual(poster.posted, ["live"])
  }

  func testAVideoPublishedBeforeTheLastCheckStillAlerts() async throws {
    let alerts = makeAlerts()
    _ = await alerts.check(inForeground: false)

    clock += 900
    service.items = [("late", -3_600, false), ("ancient", -90_000, false), ("read", 5, true)]
    _ = await alerts.check(inForeground: false)

    XCTAssertEqual(poster.posted, ["late"])
  }

  func testOnlyTheNewestInterruptsWhileTheAppIsOpen() async throws {
    let alerts = makeAlerts()
    _ = await alerts.check(inForeground: true)
    service.items = (1...7).map { ("n\($0)", Double($0), false) }

    _ = await alerts.check(inForeground: true)

    XCTAssertEqual(poster.posted, ["n3", "n4", "n5", "n6", "n7"])
    XCTAssertEqual(poster.quiet, ["n3", "n4", "n5", "n6"])
  }

  func testNothingIsLostWhileThePermissionQuestionIsOpen() async throws {
    poster.status = .notDetermined
    let alerts = makeAlerts()
    _ = await alerts.check(inForeground: true)
    service.items = [("live", 10, false)]
    _ = await alerts.check(inForeground: true)
    XCTAssertEqual(poster.posted, [])

    poster.status = .granted
    _ = await alerts.check(inForeground: true)

    XCTAssertEqual(poster.posted, ["live"])
  }

  func testAnAlertThatCouldNotBePostedIsTriedAgain() async throws {
    let alerts = makeAlerts()
    _ = await alerts.check(inForeground: false)
    service.items = [("live", 10, false)]
    poster.fails = true
    _ = await alerts.check(inForeground: false)

    poster.fails = false
    _ = await alerts.check(inForeground: false)

    XCTAssertEqual(poster.posted, ["live"])
  }

  func testAListTheServerIsStillBuildingIsNoBaseline() async throws {
    service.available = false
    let alerts = makeAlerts()
    _ = await alerts.check(inForeground: true)
    XCTAssertTrue(alerts.needsBaseline)

    service.available = true
    service.items = [("old", -60, false)]
    _ = await alerts.check(inForeground: true)

    XCTAssertEqual(poster.posted, [])
  }

  func testEachAccountKeepsItsOwnAlertsAndAGuestHasNone() async throws {
    let alerts = makeAlerts()
    _ = await alerts.check(inForeground: true)
    account = "server:other"
    XCTAssertTrue(alerts.needsBaseline)

    account = nil
    let count = await alerts.check(inForeground: true)

    XCTAssertNil(count)
    XCTAssertFalse(alerts.needsBaseline)
  }

  func testPollingWithTheAppOpenAlertsAboutANewLive() async throws {
    let center = LiveNotificationCenter(service: service, alerts: makeAlerts())
    center.startPolling(interval: .milliseconds(10))
    try await Task.sleep(for: .milliseconds(60))
    XCTAssertEqual(poster.posted, [])

    service.items = [("live", 10, false)]
    try await Task.sleep(for: .milliseconds(120))
    await center.stopPollingAndWait()

    XCTAssertEqual(poster.posted, ["live"])
    XCTAssertEqual(center.unreadCount, 1)
    XCTAssertEqual(poster.badge, 1)
  }

  func testABackgroundRefreshAlertsAndUpdatesTheBadge() async throws {
    let alerts = makeAlerts()
    _ = await alerts.check(inForeground: true)
    service.items = [("live", 10, false)]
    let center = LiveNotificationCenter(service: service, alerts: alerts)

    await center.refreshInBackground()

    XCTAssertEqual(poster.posted, ["live"])
    XCTAssertEqual(center.unreadCount, 1)
    XCTAssertEqual(poster.badge, 1)
  }

  private func makeAlerts() -> LiveNotificationAlerts {
    service.now = { [weak self] in self?.clock ?? .distantPast }
    return LiveNotificationAlerts(
      service: service, poster: poster, defaults: defaults,
      scope: { [weak self] in self?.account }, now: { [weak self] in self?.clock ?? .distantPast }
    )
  }
}

private final class PosterSpy: LiveNotificationPosting {
  var status = LiveNotificationPermissionStatus.granted
  var fails = false
  private(set) var posted: [String] = []
  private(set) var quiet: [String] = []
  private(set) var badge: Int?

  func permission() async -> LiveNotificationPermissionStatus { status }

  func post(_ item: LiveNotification, quietly: Bool) async throws {
    if fails { throw CocoaError(.featureUnsupported) }
    posted.append(item.id)
    if quietly { quiet.append(item.id) }
  }

  func setBadge(_ count: Int) async throws { badge = count }
}

private final class AlertServiceStub: LiveNotificationsServiceProtocol {
  // Id, seconds from now, read.
  var items: [(String, Double, Bool)] = []
  var available = true
  var now: () -> Date = Date.init

  func unreadCount() async throws -> Int { items.filter { !$0.2 }.count }

  func notifications(page: Int, limit: Int) async throws -> LiveNotificationsPage {
    let rows: [[String: Any]] = items.map { id, offset, read in
      let created = Int64((now().timeIntervalSince1970 + offset) * 1_000)
      return [
        "id": id, "read": read, "type": "twitch_live_started", "title": "Live", "createdAt": created, "publishedAt": created,
        "channelUrl": "https://www.twitch.tv/blender_org", "channelName": "Blender", "channelAvatarUrl": "",
        "live": ["streamId": id, "login": "blender_org", "category": "Art"],
      ]
    }
    let body: [String: Any] = ["items": rows, "unreadCount": items.filter { !$0.2 }.count, "available": available]
    return try JSONDecoder().decode(LiveNotificationsPage.self, from: JSONSerialization.data(withJSONObject: body))
  }

  func markAllRead() async throws -> LiveNotificationsReadResult { throw NetworkError.invalidResponse }
  func markRead(notificationID: String) async throws -> LiveNotificationsReadResult { throw NetworkError.invalidResponse }
}
