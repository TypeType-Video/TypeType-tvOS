import XCTest
@testable import TypeTypeIOS

final class LiveWatchedRuleTests: XCTestCase {
  func testAChosenThresholdIsAPercentOfTheVideo() {
    XCTAssertTrue(LiveWatchedRule.isWatched(position: 50, duration: 100, thresholdPercent: 50))
    XCTAssertFalse(LiveWatchedRule.isWatched(position: 49, duration: 100, thresholdPercent: 50))
    XCTAssertTrue(LiveWatchedRule.isWatched(position: 100, duration: 100, thresholdPercent: 100))
  }

  func testWithoutAThresholdTheLastMinuteOrNinetyPercentCounts() {
    XCTAssertTrue(LiveWatchedRule.isWatched(position: 540, duration: 600, thresholdPercent: 0))
    XCTAssertFalse(LiveWatchedRule.isWatched(position: 539, duration: 600, thresholdPercent: 0))
    XCTAssertTrue(LiveWatchedRule.isWatched(position: 27, duration: 30, thresholdPercent: 0))
    XCTAssertFalse(LiveWatchedRule.isWatched(position: 0, duration: 30, thresholdPercent: 0))
    XCTAssertTrue(LiveWatchedRule.isWatched(position: 540, duration: 600, thresholdPercent: 30))
  }
}
