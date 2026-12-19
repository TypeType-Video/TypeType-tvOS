import XCTest
import TypeTypePlayerKit
@testable import TypeTypeIOS

final class LiveSABRSessionRenewalTests: XCTestCase {
  func testALostSessionIsReplacedAndTheSameSegmentIsServed() async throws {
    let service = ExpiringPlaybackService()
    let source = try await makeSource(service)
    _ = try await source.segment(for: .video, sequence: 7)

    service.lose(NetworkError.statusCode(404, "No active SABR playback session"))
    async let video = source.segment(for: .video, sequence: 8)
    async let audio = source.segment(for: .audio, sequence: 8)
    let segments = try await (video, audio)

    XCTAssertNotNil(segments.0)
    XCTAssertNotNil(segments.1)
    XCTAssertEqual(service.openedSessions, 2)
    XCTAssertTrue(service.served.suffix(2).allSatisfy { $0.contains("/session-2/") && $0.contains("/segment/8") })
  }

  func testTheNewSessionStartsWhereThePlayerIs() async throws {
    let service = ExpiringPlaybackService()
    let session = makeSession(service)
    let source = LiveSABRSegmentSource(session: session, service: service, audioOnly: false)
    _ = try await session.start()
    await session.updatePlayerTime(125)

    service.lose(NetworkError.statusCode(503, "The YouTube session changed", code: "sabr_session_expired"))
    _ = try await source.segment(for: .video, sequence: 30)

    XCTAssertEqual(service.startTimes, [120_000, 125_000])
  }

  func testAVideoThatIsGoneIsNotAskedForAgain() async throws {
    let service = ExpiringPlaybackService()
    let source = try await makeSource(service)
    service.lose(NetworkError.statusCode(404, "Gone", code: "content_unavailable"))
    do {
      _ = try await source.segment(for: .video, sequence: 2)
      XCTFail("The video is gone")
    } catch {}
    XCTAssertEqual(service.openedSessions, 1)
  }

  func testABlockedRenewalWaitsForTheServer() async throws {
    let service = ExpiringPlaybackService()
    let heard = HeardBlocks()
    let session = makeSession(service) { heard.add($0) }
    let source = LiveSABRSegmentSource(session: session, service: service, audioOnly: false)
    _ = try await session.start()

    let block = LiveProviderBlock(isRecovering: true, retryAfterMilliseconds: 1_000)
    service.lose(NetworkError.providerBlocked(block))
    service.refusals = [NetworkError.providerBlocked(block)]
    let segment = try await source.segment(for: .video, sequence: 3)

    XCTAssertNotNil(segment)
    XCTAssertEqual(heard.values, [block, nil])
    XCTAssertEqual(service.openedSessions, 2)
  }

  private func makeSource(_ service: ExpiringPlaybackService) async throws -> LiveSABRSegmentSource {
    let session = makeSession(service)
    _ = try await session.start()
    return LiveSABRSegmentSource(session: session, service: service, audioOnly: false)
  }

  private func makeSession(
    _ service: ExpiringPlaybackService, onBlock: (@Sendable (LiveProviderBlock?) -> Void)? = nil
  ) -> LiveSABRPlaybackSession {
    LiveSABRPlaybackSession(
      service: service, preparation: LiveSABRPlaybackSessionTests.preparation(), providerBlockHandler: onBlock
    )
  }
}

private final class HeardBlocks: @unchecked Sendable {
  private let lock = NSLock()
  private var blocks: [LiveProviderBlock?] = []
  var values: [LiveProviderBlock?] { lock.withLock { blocks } }
  func add(_ block: LiveProviderBlock?) { lock.withLock { blocks.append(block) } }
}

private final class ExpiringPlaybackService: RecoveryPlaybackService, @unchecked Sendable {
  private let lock = NSLock()
  private var failure: Error?
  private var lostSessions: Set<String> = []
  private var opened: [Int64] = []
  private var paths: [String] = []
  var refusals: [Error] = []

  var openedSessions: Int { lock.withLock { opened.count } }
  var startTimes: [Int64] { lock.withLock { opened } }
  var served: [String] { lock.withLock { paths } }

  func lose(_ error: Error) {
    lock.withLock {
      failure = error
      lostSessions.insert("session-\(opened.count)")
    }
  }

  override func createSABRPlayback(
    videoID: String, request: LiveSABRPlaybackRequest
  ) async throws -> LiveSABRPlaybackControl {
    if !refusals.isEmpty { throw refusals.removeFirst() }
    let created = try await super.createSABRPlayback(videoID: videoID, request: request)
    let number = lock.withLock {
      opened.append(request.startTimeMS)
      return opened.count
    }
    return LiveSABRPlaybackControl(
      sessionID: "session-\(number)", videoID: created.videoID, videoItag: created.videoItag,
      audioItag: created.audioItag, audioTrackID: created.audioTrackID, startTimeMS: created.startTimeMS,
      generation: created.generation, ready: created.ready, status: created.status,
      retryAfterMS: created.retryAfterMS, live: nil
    )
  }

  override func resourceData(for assetURL: URL) async throws -> Data {
    let path = assetURL.path
    try lock.withLock {
      if let failure, lostSessions.contains(where: { path.contains("/\($0)/") }) { throw failure }
      paths.append(path)
    }
    return Data([1])
  }
}
