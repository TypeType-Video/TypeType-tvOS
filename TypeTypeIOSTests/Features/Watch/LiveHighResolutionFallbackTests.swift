import TypeTypePlayerKit
import XCTest
@testable import TypeTypeIOS

@MainActor
final class LiveHighResolutionFallbackTests: XCTestCase {
  private let sources = LivePlaybackFixtures.youtube4K

  private func source(_ itag: Int) throws -> LivePlaybackVideoSource {
    try XCTUnwrap(sources.first { $0.itag == itag })
  }

  private func controller(playing itag: Int, pickedByHand: Bool = false) throws -> LivePlayerController {
    let dependencies = AppDependencies.live(
      platform: LivePlatformServices(
        orientationLock: LiveOrientationLock(),
        backgroundRefresh: LiveBackgroundRefreshCoordinator()
      ),
      crashReports: LiveCrashReportArchive()
    )
    let controller = LivePlayerController(video: LiveVideoItemFixture.make(), dependencies: dependencies)
    let stream = LivePlaybackFixtures.stream()
    let video = try source(itag)
    controller.settings.disableWatchHistory = true
    controller.stream = stream
    controller.duration = 300
    controller.preparation = LivePlaybackPreparation(
      stream: stream, assetURL: nil, usesAuthenticatedLoader: true, video: video, audio: LivePlaybackFixtures.audio,
      providerPlayback: nil, subtitles: [], resumeTime: 42, isSABR: true, audioOnly: false
    )
    if pickedByHand {
      controller.selectedVideoItag = video.itag
      controller.selectedVideoSourceID = video.selectionID
    }
    addTeardownBlock { @MainActor in controller.stop() }
    return controller
  }

  func testAFailingDecoderEndsIn1080pOnceAtTheSamePlace() throws {
    let controller = try controller(playing: 315)
    XCTAssertTrue(controller.allowsHighResolution)
    XCTAssertTrue(controller.highResolutionFailed(VideoDecoderFailure.broken(-12_909), detail: "test"))
    XCTAssertEqual(controller.standardVideoReason, .decoder)
    XCTAssertEqual(controller.position, 42)
    XCTAssertEqual(controller.state, .loading)
    XCTAssertFalse(controller.preferences.allowsHighResolution)
    XCTAssertNil(controller.selectedVideoItag)
    XCTAssertFalse(controller.highResolutionFailed(VideoDecoderFailure.broken(-12_909), detail: "again"))
  }

  func testAQualityPickedByHandBecomesTheBestH264() throws {
    let controller = try controller(playing: 315, pickedByHand: true)
    XCTAssertTrue(controller.highResolutionFailed(VideoDecoderFailure.tooSlow(dropped: 40, of: 120), detail: "test"))
    XCTAssertEqual(controller.standardVideoReason, .tooHeavy)
    XCTAssertEqual(controller.selectedVideoItag, 299)
    XCTAssertEqual(controller.selectedVideoResolution, 1_080)
  }

  func testAnOrdinaryFailureIsTheConnection() throws {
    let controller = try controller(playing: 308)
    XCTAssertTrue(controller.highResolutionFailed(URLError(.timedOut), detail: "test"))
    XCTAssertEqual(controller.standardVideoReason, .connection)
  }

  func testAutomaticPickedInThePlayerLiftsTheAccountQuality() throws {
    let controller = try controller(playing: 299)
    XCTAssertEqual(controller.startQuality, "1080p")
    XCTAssertFalse(controller.isAutomaticQuality)
    XCTAssertEqual(controller.videoQualityLabel, "1080p")
    controller.standardVideoReason = .connection
    controller.selectVideoResolution(nil)
    XCTAssertTrue(controller.isAutomaticQuality)
    XCTAssertNil(controller.standardVideoReason)
    XCTAssertEqual(controller.preferences.quality, "auto")
    controller.selectVideoResolution(720)
    XCTAssertEqual(controller.selectedVideoItag, 298)
    XCTAssertFalse(controller.isAutomaticQuality)
  }

  func testH264IsNotConcerned() throws {
    let controller = try controller(playing: 299)
    XCTAssertFalse(controller.highResolutionFailed(URLError(.timedOut), detail: "test"))
    XCTAssertNil(controller.standardVideoReason)
  }

  func testPickingAgainGivesAnotherChanceUnlessTheDecoderFailed() throws {
    let controller = try controller(playing: 299)
    controller.standardVideoReason = .connection
    controller.reconsiderHighResolution(for: try source(299))
    XCTAssertEqual(controller.standardVideoReason, .connection)
    controller.reconsiderHighResolution(for: try source(315))
    XCTAssertNil(controller.standardVideoReason)
    controller.standardVideoReason = .decoder
    controller.reconsiderHighResolution(for: try source(315))
    XCTAssertEqual(controller.standardVideoReason, .decoder)
  }
}
