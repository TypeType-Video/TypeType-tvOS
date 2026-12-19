import XCTest
@testable import TypeTypeIOS

final class LiveHighResolutionSelectionTests: XCTestCase {
  private let sources = LivePlaybackFixtures.youtube4K

  private func capabilities(
    height: Int = 2_160,
    hdr: Bool = false,
    decodes: Bool = true,
    automatic: Bool = true
  ) -> LiveVideoCapabilities {
    LiveVideoCapabilities(
      display: .init(height: height, showsHDR: hdr), automaticGoesAbove1080p: automatic, decodesVP9: { decodes }
    )
  }

  private func chosen(
    _ capabilities: LiveVideoCapabilities,
    quality: String = "auto",
    codec: String = "recommended",
    itag: Int? = nil,
    audioOnly: Bool = false,
    allowed: Bool = true,
    stream: LivePlaybackStream = LivePlaybackFixtures.stream()
  ) throws -> Int? {
    let service = LivePlaybackService(
      apiClient: JSONClientStub(),
      serverURLProvider: { URL(string: "https://watch.example.org/api") },
      videoCapabilities: capabilities
    )
    let preferences = LivePlaybackPreferences(
      quality: quality, preferredCodec: codec, videoItag: itag, videoSourceID: nil, audioTrackID: nil,
      audioSourceID: nil, audioOnly: audioOnly, allowsHighResolution: allowed
    )
    return try service.prepareYouTubeSABR(stream: stream, preferences: preferences).video?.itag
  }

  func testNothingAbove1080pWithoutTheDecoder() throws {
    let device = capabilities(decodes: false)
    XCTAssertEqual(device.highResolutionSources(in: sources), [])
    XCTAssertEqual(try chosen(device), 299)
    XCTAssertEqual(try chosen(device, quality: "2160p"), 299)
    XCTAssertEqual(try chosen(device, itag: 315), 299)
  }

  func testOneVP9SourcePerQualityAbove1080p() {
    let standard = capabilities().highResolutionSources(in: sources).map(\.itag)
    XCTAssertEqual(Set(standard), [308, 315])
    let hdr = capabilities(hdr: true).highResolutionSources(in: sources).map(\.itag)
    XCTAssertEqual(Set(hdr), [336, 337])
  }

  func testAutoStaysAt1080pAndHigherIsPickedByHand() throws {
    let device = capabilities(automatic: false)
    XCTAssertEqual(try chosen(device), 299)
    XCTAssertEqual(try chosen(device, itag: 315), 315)
    XCTAssertEqual(try chosen(device, quality: "1440p"), 308)
    XCTAssertEqual(try chosen(LiveVideoCapabilities(display: .init(height: 2_160), decodesVP9: { true })), 299)
  }

  func testAutoFollowsTheScreen() throws {
    XCTAssertEqual(try chosen(capabilities(height: 2_160)), 315)
    XCTAssertEqual(try chosen(capabilities(height: 2_160, hdr: true)), 337)
    XCTAssertEqual(try chosen(capabilities(height: 1_440)), 308)
    XCTAssertEqual(try chosen(capabilities(height: 1_206)), 299)
  }

  func testAutoFollowsTheConnection() throws {
    let device = capabilities()
    for _ in 0..<3 { device.throughput.note(bytes: 2_500_000, seconds: 1) }
    XCTAssertEqual(try chosen(device), 308, "20 Mbps carry 1440p, not 2160p")
    XCTAssertEqual(try chosen(device, itag: 315), 315, "a quality picked by hand is not questioned")
  }

  func testH264StaysTheChoiceUpTo1080p() throws {
    XCTAssertEqual(try chosen(capabilities(), quality: "1080p"), 299)
    XCTAssertEqual(try chosen(capabilities(), quality: "720p"), 298)
    XCTAssertEqual(try chosen(capabilities(), quality: "1080p", codec: "vp9"), 299)
    XCTAssertEqual(try chosen(capabilities(), quality: "1440p"), 308)
  }

  func testAWideFilmIsJudgedByItsNameNotItsLines() throws {
    let wide = [
      LivePlaybackFixtures.video(itag: 299, "1080p", codec: "avc1.64", bitrate: 1, size: (1_920, 804)),
      LivePlaybackFixtures.video(itag: 308, "1440p", codec: "vp9", bitrate: 1, size: (2_560, 1_072)),
    ]
    let stream = LivePlaybackFixtures.stream(wide)
    XCTAssertEqual(try chosen(capabilities(), quality: "1080p", stream: stream), 299)
    XCTAssertEqual(try chosen(capabilities(), quality: "1440p", stream: stream), 308)
  }

  func testSoundOnlyAndForbiddenStayInH264() throws {
    XCTAssertEqual(try chosen(capabilities(), audioOnly: true), 299)
    XCTAssertEqual(try chosen(capabilities(), allowed: false), 299)
  }

  func testWhatTheDeviceCouldNotDoIsRemembered() throws {
    let device = capabilities()
    device.noteTooHeavy(2_160)
    XCTAssertEqual(try chosen(device), 308)
    XCTAssertEqual(device.highResolutionSources(in: sources).count, 2, "still there to pick by hand")
    device.noteRefusal()
    XCTAssertEqual(device.highResolutionSources(in: sources), [])
  }

  func testThroughputNeedsRecentAndRealTransfers() {
    let throughput = LiveThroughput()
    let now = Date()
    throughput.note(bytes: 100_000, seconds: 10, at: now)
    throughput.note(bytes: 1_000_000, seconds: 1, at: now)
    XCTAssertNil(throughput.bitsPerSecond(at: now))
    XCTAssertTrue(throughput.carries(26_000_000, at: now))
    throughput.note(bytes: 1_000_000, seconds: 2, at: now)
    XCTAssertEqual(throughput.bitsPerSecond(at: now), 8_000_000)
    XCTAssertFalse(throughput.carries(26_000_000, at: now))
    XCTAssertTrue(throughput.carries(26_000_000, at: now + 3_600))
  }
}
