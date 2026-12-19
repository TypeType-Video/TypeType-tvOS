import CoreMedia
import XCTest
@testable import TypeTypePlayerKit

final class WebMInitSegmentTests: XCTestCase {
  func testReadsARealFile() throws {
    let track = try XCTUnwrap(try MediaContainer.tracks(in: WebMTestClip.initSegment).first)
    XCTAssertEqual(track.kind, .video)
    XCTAssertEqual(track.codec, MP4FourCC("vp09"))
    XCTAssertEqual([track.width, track.height], [128, 72])
    XCTAssertEqual(track.color?.isHDR, false)
    XCTAssertEqual(Array(track.configuration.prefix(5)), [1, 0, 0, 0, 0])
  }

  func testReadsAnHDRHeaderCutAtTheFirstSegment() throws {
    let data = WebMTestElements.initSegment(
      features: [1, 1, 2, 2, 1, 51, 3, 1, 10, 4, 1, 0],
      colour: WebMTestElements.hdrColour,
      cues: [0, 5_606, 11_211]
    )
    let track = try XCTUnwrap(try MediaContainer.tracks(in: data).first)
    XCTAssertEqual(Array(track.configuration), [1, 0, 0, 0, 2, 51, 0xA0, 9, 16, 9, 0, 0])
    let color = try XCTUnwrap(track.color)
    XCTAssertTrue(color.isHDR)
    XCTAssertEqual(color.bitDepth, 10)
    XCTAssertEqual(color.contentLight.map(Array.init), [0x03, 0x47, 0x00, 0x27])
    let mastering = try XCTUnwrap(color.masteringDisplay.map(Array.init))
    XCTAssertEqual(mastering.count, 24)
    XCTAssertEqual(Array(mastering[0..<2]), [0x21, 0x34])
    XCTAssertEqual(Array(mastering[16...]), [0x00, 0x98, 0x96, 0x80, 0, 0, 0, 1])
  }

  func testTheIndexGivesTheSegmentOfATime() throws {
    let data = WebMTestElements.initSegment(cues: [0, 5_606, 11_211])
    let track = try XCTUnwrap(try MediaContainer.tracks(in: data).first)
    func sequence(_ seconds: Double) -> Int? {
      track.indexedSequence(at: CMTime(seconds: seconds, preferredTimescale: 90_000))
    }
    XCTAssertEqual([sequence(0), sequence(5.6), sequence(5.607), sequence(60)], [1, 1, 2, 3])
  }

  func testRefusesWhatItCannotPlay() {
    XCTAssertThrowsError(try MediaContainer.tracks(in: WebMTestElements.initSegment(codec: "V_AV1"))) {
      XCTAssertEqual($0 as? MP4Error, .unsupportedCodec("V_AV1"))
    }
    let encrypted = WebMTestElements.initSegment(extra: WebMTestElements.element(0x6D80, [1]))
    XCTAssertThrowsError(try MediaContainer.tracks(in: encrypted))
  }

  func testRefusesAHeaderCutInItsTracks() throws {
    let whole = WebMTestClip.initSegment
    let tracks = try XCTUnwrap(whole.range(of: Data([0x16, 0x54, 0xAE, 0x6B])))
    for cut in [0, 3, 20, 48, tracks.lowerBound, tracks.lowerBound + 4, tracks.lowerBound + 30] {
      XCTAssertThrowsError(try WebMInitSegment.tracks(in: whole.prefix(cut)), "cut at \(cut)")
    }
  }

  func testDescribesVP9WithItsColoursAndLuminance() throws {
    let data = WebMTestElements.initSegment(features: [1, 1, 2, 3, 1, 10], colour: WebMTestElements.hdrColour)
    let track = try XCTUnwrap(try MediaContainer.tracks(in: data).first)
    let format = try MP4FormatDescription.make(for: track)
    XCTAssertEqual(CMFormatDescriptionGetMediaSubType(format), kCMVideoCodecType_VP9)
    XCTAssertEqual(CMVideoFormatDescriptionGetDimensions(format).height, 2160)
    let extensions = try XCTUnwrap(CMFormatDescriptionGetExtensions(format) as? [CFString: Any])
    let atoms = try XCTUnwrap(
      extensions[kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms] as? [String: Data]
    )
    XCTAssertEqual(atoms["vpcC"], track.configuration)
    XCTAssertEqual(
      extensions[kCMFormatDescriptionExtension_TransferFunction] as? String,
      kCMFormatDescriptionTransferFunction_SMPTE_ST_2084_PQ as String
    )
    XCTAssertEqual((extensions[kCMFormatDescriptionExtension_MasteringDisplayColorVolume] as? Data)?.count, 24)
    XCTAssertEqual((extensions[kCMFormatDescriptionExtension_ContentLightLevelInfo] as? Data)?.count, 4)
  }
}
