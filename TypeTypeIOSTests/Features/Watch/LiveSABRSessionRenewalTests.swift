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

  func testALongPauseAsksNothingThenPlaysOnFromTheSamePlace() async throws {
    let service = ExpiringPlaybackService()
    service.idleLifetime = 120
    let session = makeSession(service)
    let source = LiveSABRSegmentSource(session: session, service: service, audioOnly: false)
    _ = try await session.start()
    _ = try await source.segment(for: .video, sequence: 24)
    await session.updatePlayerTime(125)
    let servedBeforePause = service.served.count

    service.now += 3 * 3_600
    XCTAssertEqual(service.served.count, servedBeforePause)
    async let video = source.segment(for: .video, sequence: 25)
    async let audio = source.segment(for: .audio, sequence: 25)
    _ = try await (video, audio)

    XCTAssertEqual(service.startTimes, [120_000, 125_000])
    XCTAssertTrue(service.served.suffix(2).allSatisfy { $0.contains("/session-2/") })

    service.now += 60
    _ = try await source.segment(for: .video, sequence: 26)
    XCTAssertEqual(service.openedSessions, 2)
  }

  func testASeekAfterALongPauseOpensASessionThere() async throws {
    let service = ExpiringPlaybackService()
    service.idleLifetime = 120
    let session = makeSession(service)
    _ = try await session.start()
    service.now += 3 * 3_600
    _ = try await session.seek(to: 300)
    XCTAssertEqual(service.startTimes, [120_000, 300_000])
  }

  func testTheNewSessionReachesBackToTheSegmentBeingAwaited() async throws {
    let service = ExpiringPlaybackService()
    service.numbersSegments = true
    let session = makeSession(service)
    let source = LiveSABRSegmentSource(session: session, service: service, audioOnly: false)
    _ = try await session.start()
    await session.updatePlayerTime(381)

    service.lose(NetworkError.statusCode(404, "No active SABR playback session"))
    _ = try await source.segment(for: .video, sequence: 76)

    XCTAssertEqual(service.startTimes, [120_000, 381_000])
    let sought = try XCTUnwrap(service.seekTimes.last)
    XCTAssertEqual(service.seekTimes.count, 1)
    XCTAssertTrue((375_000..<380_000).contains(sought), "\(sought)")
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
  var numbersSegments = false
  // The server's clock: a session nobody asks anything of is forgotten after `idleLifetime`.
  var now: TimeInterval = 0
  var idleLifetime = TimeInterval.infinity
  private var lastAsked: TimeInterval = 0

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
      lastAsked = now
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

  override func loadSABRSegments(
    sessionID: String, request: LiveSABRWindowRequest
  ) async throws -> LiveSABRWindowResponse {
    let window = try await super.loadSABRSegments(sessionID: sessionID, request: request)
    guard numbersSegments else { return window }
    let index = request.playerTimeMS / 5_000
    func numbered(_ track: LiveSABRWindowTrack?) -> LiveSABRWindowTrack? {
      track.map {
        LiveSABRWindowTrack(
          mime: $0.mime, initURL: $0.initURL,
          segments: $0.segments.map {
            LiveSABRWindowSegment(
              url: $0.url.replacingOccurrences(of: "/segment/1?", with: "/segment/\(index + 1)?"),
              startMS: index * 5_000, durationMS: 5_000
            )
          }
        )
      }
    }
    return LiveSABRWindowResponse(
      sessionID: window.sessionID, generation: window.generation, ready: true, retryAfterMS: nil, status: window.status,
      durationMS: window.durationMS, endOfStream: false, audio: numbered(window.audio), video: numbered(window.video),
      startTimeMS: window.startTimeMS, playerTimeMS: window.playerTimeMS, readerHeadMS: window.readerHeadMS,
      readerTailMS: window.readerTailMS, bufferedEdgeMS: window.bufferedEdgeMS, terminalError: nil, recoveryAction: nil,
      retryVideoItags: nil, live: nil
    )
  }

  override func resourceData(for assetURL: URL) async throws -> Data {
    let path = assetURL.path
    try lock.withLock {
      if now - lastAsked > idleLifetime {
        lostSessions.insert("session-\(opened.count)")
        failure = failure ?? NetworkError.statusCode(404, "No active SABR playback session")
        throw NetworkError.statusCode(404, "No active SABR playback session")
      }
      lastAsked = now
      if let failure, lostSessions.contains(where: { path.contains("/\($0)/") }) { throw failure }
      paths.append(path)
    }
    return Data([1])
  }
  override func seekSABRPlayback(
    sessionID: String, request: LiveSABRPlaybackRequest
  ) async throws -> LiveSABRPlaybackControl {
    if lock.withLock({ now - lastAsked > idleLifetime }) { throw NetworkError.statusCode(404, "No active SABR playback session") }
    return try await super.seekSABRPlayback(sessionID: sessionID, request: request)
  }
}
