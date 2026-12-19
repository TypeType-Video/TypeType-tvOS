import XCTest
@testable import TypeTypeIOS

final class LiveStartQualityTests: XCTestCase {
  func testTheLowerOfTheTwoQualitiesWins() {
    XCTAssertEqual(LiveStartQuality.limited("2160p", to: "1080p"), "1080p")
    XCTAssertEqual(LiveStartQuality.limited("480p", to: "1080p"), "480p")
    XCTAssertEqual(LiveStartQuality.limited("1080p", to: "360p"), "360p")
  }

  func testAutomaticStaysAutomaticUnlessTheLimitIsBelowItsCeiling() {
    XCTAssertEqual(LiveStartQuality.limited("auto", to: "1080p"), "auto")
    XCTAssertEqual(LiveStartQuality.limited("auto", to: "480p"), "480p")
  }

  func testPreferencesSavedBeforeTheSettingKeepTheDefault() throws {
    let saved = try JSONDecoder().decode(LiveAppPreferences.self, from: Data("{}".utf8))
    XCTAssertEqual(saved.playerMobileDataQuality, "1080p")
  }
}
