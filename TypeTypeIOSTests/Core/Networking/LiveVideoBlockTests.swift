import XCTest
@testable import TypeTypeIOS

final class LiveVideoBlockTests: XCTestCase {
  func testTheServerSaysWhyAndWhereToWatch() throws {
    let block = try XCTUnwrap(refusal(403, "geographic_restriction"))
    XCTAssertEqual(block.reason, .region)
    XCTAssertEqual(block.youtubeURL?.absoluteString, "https://www.youtube.com/watch?v=abc")
    XCTAssertFalse(block.offersRetry)
    XCTAssertTrue(block.isSkipped)
    XCTAssertEqual(block.message, LiveUserError.regionBlocked.message)
  }

  func testAnAccountCanBeAllThatIsMissing() throws {
    let block = try XCTUnwrap(refusal(400, LiveVideoBlock.accountCode, restriction: "age_restricted"))
    XCTAssertEqual(block.reason, .ageRestricted)
    XCTAssertTrue(block.needsYouTubeAccount)
    XCTAssertTrue(block.offersRetry)
    XCTAssertFalse(block.isSkipped)
    XCTAssertNotEqual(block.message, LiveUserError.ageRestricted.message)
  }

  func testAVideoToComeCanBeAskedAgain() throws {
    for code in ["live_not_started", "scheduled_premiere"] {
      XCTAssertTrue(try XCTUnwrap(refusal(409, code)).offersRetry)
    }
  }

  func testACodeAloneStillNamesTheReason() {
    let block = LiveVideoBlock(NetworkError.statusCode(403, "Paid", code: "paid_content"))
    XCTAssertEqual(block?.reason, .paid)
    XCTAssertNil(block?.youtubeURL)
    XCTAssertEqual(block?.offersRetry, true)
    XCTAssertNil(LiveVideoBlock(NetworkError.statusCode(404, "No session")))
    XCTAssertNil(LiveVideoBlock(NetworkError.transport))
  }

  func testOnlyAYouTubeLinkIsFollowed() {
    let body = Data(#"{"code":"paid_content","restriction":"paid_content","youtubeUrl":"https://example.test/a"}"#.utf8)
    XCTAssertNil(LiveVideoBlock(status: 403, code: "paid_content", data: body))
  }

  private func refusal(_ status: Int, _ code: String, restriction: String? = nil) -> LiveVideoBlock? {
    let body = """
    {"error":"-","code":"\(code)","restriction":"\(restriction ?? code)","youtubeUrl":"https://www.youtube.com/watch?v=abc"}
    """
    return LiveVideoBlock(status: status, code: code, data: Data(body.utf8))
  }
}
