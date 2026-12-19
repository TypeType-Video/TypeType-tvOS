import XCTest
@testable import TypeTypeIOS

final class LiveAutomaticQualityTests: XCTestCase {
  func testTheLimitFollowsTheConnection() {
    let expected: [(Double?, Int?)] = [
      (nil, nil), (30_000_000, 2_160), (13_000_000, 1_440), (6_500_000, 1_080), (6_000_000, 720), (2_000_000, 480),
      (300_000, 360),
    ]
    for (speed, height) in expected { XCTAssertEqual(LiveAutomaticQuality.limit(for: speed), height) }
  }

  func testOnlyASlowConnectionLowersTheQuality() {
    XCTAssertEqual(LiveAutomaticQuality.lowered(from: 1_080, latest: 2_000_000), 480)
    XCTAssertNil(LiveAutomaticQuality.lowered(from: 1_080, latest: 20_000_000))
    XCTAssertNil(LiveAutomaticQuality.lowered(from: 1_080, latest: nil))
    XCTAssertNil(LiveAutomaticQuality.lowered(from: 360, latest: 100_000))
  }

  func testTheLatestSpeedForgetsTheFastStart() {
    let throughput = LiveThroughput()
    let now = Date()
    throughput.note(bytes: 2_500_000, seconds: 0.5, at: now)
    XCTAssertNil(throughput.latestBitsPerSecond(at: now))
    for _ in 0..<2 { throughput.note(bytes: 1_250_000, seconds: 5, at: now) }
    XCTAssertEqual(throughput.latestBitsPerSecond(at: now), 2_000_000)
    XCTAssertEqual(throughput.bitsPerSecond(at: now), 40_000_000)
  }

  func testAutoOpensAtWhatTheConnectionCarries() throws {
    let capabilities = LiveVideoCapabilities(decodesVP9: { false })
    for _ in 0..<2 { capabilities.throughput.note(bytes: 2_500_000, seconds: 4) }
    XCTAssertEqual(try height(capabilities, quality: "auto"), 720)
    XCTAssertEqual(try height(capabilities, quality: "1080p"), 1_080, "a chosen quality is not questioned")
    XCTAssertEqual(try height(LiveVideoCapabilities(decodesVP9: { false }), quality: "auto", limit: 720), 720)
  }

  private func height(_ capabilities: LiveVideoCapabilities, quality: String, limit: Int? = nil) throws -> Int? {
    let service = LivePlaybackService(
      apiClient: JSONClientStub(), serverURLProvider: { URL(string: "https://watch.example.org/api") },
      videoCapabilities: capabilities
    )
    let preferences = LivePlaybackPreferences(quality: quality, audioOnly: false, automaticLimit: limit)
    return try service.prepareYouTubeSABR(stream: LivePlaybackFixtures.stream(), preferences: preferences)
      .video?.effectiveHeight
  }
}
