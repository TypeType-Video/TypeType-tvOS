import XCTest
@testable import TypeTypePlayerKit

final class WebMClusterTests: XCTestCase {
  private func track(_ data: Data = WebMTestClip.initSegment) throws -> MP4TrackInfo {
    try XCTUnwrap(try MediaContainer.tracks(in: data).first)
  }

  func testReadsTheFramesOfARealSegment() throws {
    let samples = try MediaContainer.samples(in: WebMTestClip.cluster, track: try track())
    XCTAssertEqual(samples.count, 30)
    XCTAssertEqual(samples.indices.filter { samples[$0].isSync }, [0, 12, 24])
    XCTAssertEqual(samples.prefix(4).map(\.size), [966, 17, 17, 17])
    XCTAssertEqual(samples.map(\.presentationTime), (0..<30).map { Int64($0) * 4_000 })
    XCTAssertTrue(samples.allSatisfy { $0.duration == 4_000 })
    let first = WebMTestClip.cluster[samples[0].offset]
    XCTAssertEqual(first >> 6, 0b10, "a VP9 frame starts with its marker")
  }

  func testReadsBlockGroupsAndEndsAtTheNextSegment() throws {
    let info = try track(WebMTestElements.initSegment(cues: [0, 1_000, 2_000]))
    let group = WebMTestElements.element(0xA0, WebMTestElements.element(0xA1, [0x81, 0, 40, 0, 9])
      + WebMTestElements.number(0xFB, 40))
    let data = WebMTestElements.cluster(
      at: 1_000,
      WebMTestElements.simpleBlock(0) + WebMTestElements.simpleBlock(5, track: 2) + group
    )
    let samples = try MediaContainer.samples(in: data, track: info)
    XCTAssertEqual(samples.map(\.presentationTime), [240_000, 249_600])
    XCTAssertEqual(samples.map(\.isSync), [true, false])
    XCTAssertEqual(samples.last?.duration, 230_400)
  }

  func testRefusesCutOrDisorderedSegments() throws {
    let info = try track()
    let whole = WebMTestClip.cluster
    for cut in stride(from: 1, to: whole.count, by: 97) {
      XCTAssertThrowsError(try MediaContainer.samples(in: whole.prefix(cut), track: info), "cut at \(cut)")
    }
    let laced = WebMTestElements.cluster(at: 0, WebMTestElements.simpleBlock(0, flags: 0x82))
    XCTAssertThrowsError(try MediaContainer.samples(in: laced, track: info))
    let backwards = WebMTestElements.cluster(at: 0, WebMTestElements.simpleBlock(40) + WebMTestElements.simpleBlock(0))
    XCTAssertThrowsError(try MediaContainer.samples(in: backwards, track: info))
  }

  func testDamagedBytesNeverCrash() throws {
    let info = try track()
    var seed: UInt64 = 42
    func random(_ bound: Int) -> Int {
      seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
      return Int(seed >> 33) % bound
    }
    for _ in 0..<3_000 {
      var header = WebMTestElements.initSegment(colour: WebMTestElements.hdrColour, cues: [0, 900])
      var cluster = WebMTestClip.cluster
      for _ in 0..<(1 + random(4)) {
        header[random(header.count)] = UInt8(random(256))
        cluster[random(cluster.count)] = UInt8(random(256))
      }
      _ = try? MediaContainer.tracks(in: header)
      _ = try? MediaContainer.samples(in: cluster, track: info)
    }
  }
}

final class FrameCadenceTests: XCTestCase {
  private func milliseconds(_ rate: Double, count: Int, from start: Int = 0) -> [Int64] {
    (start..<(start + count)).map { Int64((Double($0) * 1_000 / rate).rounded()) * 240 }
  }

  func testPutsRoundedTimesBackOnTheirGrid() {
    for (rate, unit) in [(24_000.0 / 1_001, 10_010), (25, 9_600), (30, 8_000), (60_000.0 / 1_001, 4_004), (60, 4_000)] {
      let cadence = FrameCadence(times: milliseconds(rate, count: 300, from: 900), timescale: 240_000)
      XCTAssertEqual(cadence.frameDuration, Int64(unit), "\(rate)")
      XCTAssertEqual(cadence.time(at: 10), Int64(910 * unit))
    }
  }

  func testTellsCloseRatesApartOverAShortSegment() {
    for (rate, unit) in [(60_000.0 / 1_001, 4_004), (60, 4_000), (24_000.0 / 1_001, 10_010), (24, 10_000)] {
      let cadence = FrameCadence(times: milliseconds(rate, count: 48), timescale: 240_000)
      XCTAssertEqual(cadence.frameDuration, Int64(unit), "\(rate)")
    }
  }

  func testLeavesUnevenTimesAlone() {
    let times: [Int64] = [0, 13, 60, 71, 130, 141, 190, 207, 260].map { $0 * 240 }
    let cadence = FrameCadence(times: times, timescale: 240_000)
    XCTAssertNil(cadence.frameDuration)
    XCTAssertEqual(times.indices.map(cadence.time), times)
    XCTAssertEqual(cadence.lastDuration(until: 70_000), 70_000 - 62_400)
  }
}
