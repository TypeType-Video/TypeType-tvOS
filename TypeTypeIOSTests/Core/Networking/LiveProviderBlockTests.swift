import XCTest
@testable import TypeTypeIOS

final class LiveProviderBlockTests: XCTestCase {
  func testOnlyABlockThatTellsWhenToAskAgainIsWaitedFor() {
    let body = Data(#"{"code":"provider_access_blocked","recovering":true,"retryAfterMs":2000}"#.utf8)
    XCTAssertEqual(
      LiveProviderBlock(status: 503, code: "provider_access_blocked", data: body),
      LiveProviderBlock(isRecovering: true, retryAfterMilliseconds: 2_000)
    )
    XCTAssertNil(LiveProviderBlock(status: 503, code: "provider_access_blocked", data: Data("{}".utf8)))
    XCTAssertNil(LiveProviderBlock(status: 503, code: "sabr_session_failed", data: body))
  }

  func testTheDelayNeverMakesATightLoop() {
    XCTAssertEqual(LiveProviderBlock(isRecovering: true, retryAfterMilliseconds: 0).delay, .seconds(1))
    XCTAssertEqual(LiveProviderBlock(isRecovering: false, retryAfterMilliseconds: 60_000).delay, .seconds(60))
  }

  func testTheServersDelayIsNeverShortened() {
    XCTAssertEqual(LiveProviderBlock(isRecovering: false, retryAfterMilliseconds: 600_000).delay, .seconds(600))
    XCTAssertEqual(
      LiveProviderBlock(status: 503, code: "provider_access_blocked", data: Data("{}".utf8), retryAfterSeconds: 60),
      LiveProviderBlock(isRecovering: false, retryAfterMilliseconds: 60_000)
    )
  }

  func testWaitsAsLongAsTheServerSaysThenGoesOn() async throws {
    let recovering = LiveProviderBlock(isRecovering: true, retryAfterMilliseconds: 2_000)
    var answers: [LiveProviderBlock?] = [recovering, recovering, nil]
    var sleeps: [Duration] = []
    var heard: [LiveProviderBlock?] = []

    let value = try await LiveProviderBlock.waitOut(sleep: { sleeps.append($0) }, onWait: { heard.append($0) }) {
      if let block = answers.removeFirst() { throw NetworkError.providerBlocked(block) }
      return 7
    }

    XCTAssertEqual(value, 7)
    XCTAssertEqual(sleeps, [.seconds(2), .seconds(2)])
    XCTAssertEqual(heard, [recovering, recovering, nil])
  }

  func testGivesUpAfterTheLongestWait() async {
    let block = LiveProviderBlock(isRecovering: false, retryAfterMilliseconds: 60_000)
    var tries = 0
    do {
      _ = try await LiveProviderBlock.waitOut(longest: .seconds(180), sleep: { _ in }, onWait: { _ in }) {
        tries += 1
        throw NetworkError.providerBlocked(block)
      }
      XCTFail("The wait never ends")
    } catch {
      XCTAssertTrue((error as? NetworkError)?.isProviderBlock == true)
    }
    XCTAssertEqual(tries, 4)
  }

  func testTheMessageSaysWhenAWaitIsLong() {
    let start = Date()
    let block = LiveProviderBlock(isRecovering: true, retryAfterMilliseconds: 2_000)
    let first = LiveProviderBlockNotice(block, after: nil, now: start)
    let later = LiveProviderBlockNotice(block, after: first, now: start.addingTimeInterval(70))
    XCTAssertEqual(later.since, start)
    XCTAssertNotEqual(first.detail, later.detail)
    XCTAssertNil(first.countdown)
    XCTAssertNotNil(LiveProviderBlockNotice(.init(isRecovering: false, retryAfterMilliseconds: 60_000), after: nil).countdown)
  }
}
