import XCTest
@testable import TypeTypeIOS

@MainActor
final class LiveVideoHiderTests: XCTestCase {
  private let video = LiveVideoItemFixture.make()

  func testHidesOnlyInItsRowAndNeverTouchesTheHistory() async throws {
    let client = JSONClientStub(["/hidden-videos": (204, "")])
    let hidden = LiveHiddenVideos()
    try await hider(client, hidden).setHidden(true, video, in: .continueWatching)

    XCTAssertTrue(hidden.isHidden(video, in: .continueWatching))
    XCTAssertEqual(hidden.visible([video], in: .continueWatching), [])
    XCTAssertEqual(hidden.visible([video], in: .subscriptions), [video])
    XCTAssertEqual(client.endpoints.map(\.path), ["/hidden-videos"])
    XCTAssertEqual(client.endpoints.first?.method, .put)
    XCTAssertEqual(client.sentBody, ["url": video.url, "place": "continue", "hidden": true])
  }

  func testUndoSendsTheVideoBack() async throws {
    let client = JSONClientStub(["/hidden-videos": (204, "")])
    let hidden = LiveHiddenVideos()
    try await hider(client, hidden).setHidden(true, video, in: .subscriptions)
    try await hider(client, hidden).setHidden(false, video, in: .subscriptions)

    XCTAssertFalse(hidden.isHidden(video, in: .subscriptions))
    XCTAssertEqual(client.sentBody, ["url": video.url, "place": "subscriptions", "hidden": false])
  }

  func testRefusedChangePutsTheVideoBackAndSaysWhy() async {
    let hidden = LiveHiddenVideos()
    do {
      try await hider(JSONClientStub(["/hidden-videos": (500, "")]), hidden).setHidden(true, video, in: .continueWatching)
      XCTFail("A refused change should be reported.")
    } catch {
      XCTAssertFalse(hidden.isHidden(video, in: .continueWatching))
    }
  }

  func testAnInstanceWithoutTheRouteAsksForAnUpdate() async {
    for status in [404, 405] {
      do {
        try await hider(JSONClientStub(["/hidden-videos": (status, "")]), LiveHiddenVideos())
          .setHidden(true, video, in: .continueWatching)
        XCTFail("An older instance cannot hide videos.")
      } catch {
        XCTAssertTrue(error is LiveHiddenPlaceError)
      }
    }
  }

  func testAReloadedListDecidesOnlyForWhatWasSavedBeforeIt() async throws {
    let hidden = LiveHiddenVideos()
    let later = LiveVideoItemFixture.make(id: "video-2", url: "https://www.youtube.com/watch?v=video-2")
    try await hider(JSONClientStub(["/hidden-videos": (204, "")]), hidden).setHidden(true, video, in: .continueWatching)
    let saved = hidden.confirmedIDs(in: .continueWatching)
    hidden.setHidden(true, later, in: .continueWatching)
    hidden.forget(saved, in: .continueWatching)

    XCTAssertFalse(hidden.isHidden(video, in: .continueWatching))
    XCTAssertTrue(hidden.isHidden(later, in: .continueWatching))
  }

  private func hider(_ client: JSONClientStub, _ hidden: LiveHiddenVideos) -> LiveVideoHider {
    LiveVideoHider(service: LiveHiddenPlaceService(apiClient: client), hidden: hidden)
  }
}
