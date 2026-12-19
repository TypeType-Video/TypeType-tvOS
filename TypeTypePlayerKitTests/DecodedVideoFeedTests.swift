import AVFoundation
import XCTest
@testable import TypeTypePlayerKit

final class DecodedVideoFeedTests: XCTestCase {
  private let screen = FakeScreen()
  private let decoders = FakeDecoders()

  private func feed(color: VideoColor? = nil) throws -> DecodedVideoFeed {
    let screen = screen
    let decoders = decoders
    return try DecodedVideoFeed(color: color, output: screen.output) { try decoders.make() }
  }

  private func segment(hiddenBefore: CMTime? = nil) throws -> CMSampleBuffer {
    let track = try XCTUnwrap(try MediaContainer.tracks(in: WebMTestClip.initSegment).first)
    return try MP4SampleBuffers.make(
      samples: try MediaContainer.samples(in: WebMTestClip.cluster, track: track),
      data: WebMTestClip.cluster,
      timescale: track.timescale,
      format: try MP4FormatDescription.make(for: track),
      hiddenBefore: hiddenBefore
    )
  }

  private func eventually(_ condition: @escaping () -> Bool, line: UInt = #line) async {
    for _ in 0..<400 where !condition() { try? await Task.sleep(for: .milliseconds(5)) }
    XCTAssertTrue(condition(), line: line)
  }

  func testDecodesOnlyAFewFramesAheadOfTheClock() async throws {
    let feed = try feed()
    try feed.enqueue(try segment())
    try await feed.waitForFirstFrame()
    try await Task.sleep(for: .milliseconds(200))
    XCTAssertEqual(screen.frames.count, DecodedVideoFeed.framesAhead + 1)
    screen.move(to: 0.12, running: true)
    await eventually { self.screen.frames.count == 16 }
    screen.move(to: 0.25, running: true)
    await eventually { self.screen.frames.count == 24 }
    XCTAssertEqual(screen.frames, (0..<24).map { Double($0) / 60 })
    feed.stop()
  }

  func testPicturesComeOutInOrderWhateverTheDecoderDoes() async throws {
    decoders.delays = true
    let feed = try feed()
    screen.move(to: 1, running: false)
    try feed.enqueue(try segment())
    await eventually { self.screen.frames.count == 30 }
    XCTAssertEqual(screen.frames, screen.frames.sorted())
  }

  func testASeekHidesTheFramesBeforeItsTarget() async throws {
    let feed = try feed()
    let target = CMTime(value: 10, timescale: 60)
    feed.restart(at: target)
    try feed.enqueue(try segment(hiddenBefore: target))
    try await feed.waitForFirstFrame()
    XCTAssertEqual(screen.frames.first, 10.0 / 60)
    XCTAssertGreaterThanOrEqual(decoders.decoded, 11)
    feed.stop()
  }

  func testAFrameDecodedForAnOldPositionIsNeverShown() async throws {
    decoders.holds = true
    let feed = try feed()
    try feed.enqueue(try segment())
    await eventually { self.decoders.held > 0 }
    feed.restart(at: CMTime(value: 1, timescale: 1))
    decoders.releaseHeld()
    try await Task.sleep(for: .milliseconds(50))
    XCTAssertEqual(screen.frames, [])
    XCTAssertEqual(decoders.made, 1, "a seek keeps the same session")
  }

  func testARefusedDecoderIsSaidAtOnce() {
    decoders.refuses = true
    XCTAssertThrowsError(try feed()) { XCTAssertEqual($0 as? VideoDecoderFailure, .refused(-12_906)) }
  }

  func testADecoderThatBreaksFailsOnce() async throws {
    decoders.breaks = true
    let feed = try feed()
    let failures = Counter()
    feed.onFailure = { _ in failures.add() }
    try feed.enqueue(try segment())
    do {
      try await feed.waitForFirstFrame()
      XCTFail("no picture can come")
    } catch {
      XCTAssertEqual(error as? VideoDecoderFailure, .broken(-12_909))
    }
    try await Task.sleep(for: .milliseconds(50))
    XCTAssertEqual(failures.value, 1)
  }

  func testALostSessionComesBackOnAKeyFrameOnceOnScreen() async throws {
    let feed = try feed()
    feed.setInBackground(true)
    decoders.losesSession = true
    try feed.enqueue(try segment())
    try await feed.waitForFirstFrame()
    XCTAssertTrue(feed.isSessionLost)
    XCTAssertEqual(decoders.made, 1)
    decoders.losesSession = false
    feed.setInBackground(false)
    feed.restart(at: .zero)
    try feed.enqueue(try segment())
    try await feed.waitForFirstFrame()
    XCTAssertEqual(decoders.made, 2)
    XCTAssertFalse(feed.isSessionLost)
    feed.stop()
  }

  func testEveryPictureCarriesTheLuminanceOfTheStream() async throws {
    let data = WebMTestElements.initSegment(features: [1, 1, 2, 3, 1, 10], colour: WebMTestElements.hdrColour)
    let color = try XCTUnwrap(try MediaContainer.tracks(in: data).first?.color)
    let feed = try feed(color: color)
    try feed.enqueue(try segment())
    try await feed.waitForFirstFrame()
    let image = try XCTUnwrap(screen.image)
    let light = CVBufferCopyAttachment(image, kCVImageBufferContentLightLevelInfoKey, nil) as? Data
    let mastering = CVBufferCopyAttachment(image, kCVImageBufferMasteringDisplayColorVolumeKey, nil) as? Data
    XCTAssertEqual(light, color.contentLight)
    XCTAssertEqual(mastering, color.masteringDisplay)
    feed.stop()
  }

  func testDecodesARealVP9ClipWhereTheHardwareCan() async throws {
    try XCTSkipUnless(VideoDecoderSupport.decodesVP9, "no VP9 decoder on this machine")
    let track = try XCTUnwrap(try MediaContainer.tracks(in: WebMTestClip.initSegment).first)
    let format = try MP4FormatDescription.make(for: track)
    let feed = try DecodedVideoFeed(color: track.color, output: screen.output) { try HardwareFrameDecoder(format: format) }
    screen.move(to: 1, running: false)
    try feed.enqueue(try segment())
    await eventually { self.screen.frames.count == 30 }
    XCTAssertEqual(screen.image.map(CVPixelBufferGetWidth), 128)
  }
}

final class FrameDropMonitorTests: XCTestCase {
  func testForgivesAHiccupButNotASlowDecoder() {
    var monitor = FrameDropMonitor()
    for _ in 0..<200 { monitor.noteShown() }
    for _ in 0..<30 { monitor.noteLate() }
    XCTAssertFalse(monitor.isTooSlow)
    monitor.noteLate()
    XCTAssertTrue(monitor.isTooSlow)
    monitor.startOver()
    XCTAssertFalse(monitor.isTooSlow)
    XCTAssertEqual(monitor.dropped, 31)
  }

  func testAFewFailuresInARowMeanABrokenDecoder() {
    var monitor = FrameDropMonitor()
    for _ in 0..<7 { monitor.noteFailed() }
    monitor.noteShown()
    for _ in 0..<7 { monitor.noteFailed() }
    XCTAssertFalse(monitor.isBroken)
    monitor.noteFailed()
    XCTAssertTrue(monitor.isBroken)
  }
}
