import XCTest
@testable import TypeTypeIOS

@MainActor
final class HomeRecommendationRowTests: XCTestCase {
  private let started = LiveVideoItemFixture.make(id: "started", url: "https://video.test/started")
  private let topic = LiveVideoItemFixture.make(id: "topic", url: "https://video.test/topic")
  private let both = LiveVideoItemFixture.make(id: "both", url: "https://video.test/both")

  func testDecodesRowsAndReadsAnOldRowWithoutItsVideos() throws {
    let body = """
    {"items":[],"nextCursor":null,"hasMore":false,"rows":[
      {"id":"r1","title":"Jazz","reason":"topic","reasonRef":"jazz","videoUrls":["https://video.test/topic"]},{"id":"r2"}]}
    """
    let page = try JSONDecoder().decode(HomeRecommendationsPage.self, from: Data(body.utf8))
    XCTAssertEqual(page.rows?.first, row("r1", "Jazz", "topic", [topic]))
    XCTAssertEqual(page.rows?.last?.videoURLs, [])
  }

  func testStartedVideosLeaveTheSuggestionsUnlessAnotherRowListsThem() {
    let page = HomeRecommendationsPage(
      items: [started, topic, both], nextCursor: nil, hasMore: false,
      rows: [row("c", "Continue", "continue", [started, both]), row("t", "Jazz", "topic", [topic, both])]
    )
    XCTAssertEqual(page.suggestions, [topic, both])
    XCTAssertEqual(HomeRecommendationsPage(items: [started], nextCursor: nil, hasMore: false).suggestions, [started])
  }

  func testARowGoesOnOverSeveralPages() {
    let merged = HomeRecommendationRow.merging(
      [row("t", "Jazz", "topic", [topic])],
      with: [row("t", "Jazz", "topic", [topic, both]), row("n", "New", "discovery", [started])]
    )
    XCTAssertEqual(merged, [row("t", "Jazz", "topic", [topic, both]), row("n", "New", "discovery", [started])])
  }

  private func row(_ id: String, _ title: String, _ reason: String, _ videos: [LiveVideoItem]) -> HomeRecommendationRow {
    HomeRecommendationRow(id: id, title: title, reason: reason, videoURLs: videos.map(\.url))
  }
}
