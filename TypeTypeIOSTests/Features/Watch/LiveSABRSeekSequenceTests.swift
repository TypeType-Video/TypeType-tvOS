import XCTest
import TypeTypePlayerKit
@testable import TypeTypeIOS

final class LiveSABRSeekSequenceTests: XCTestCase {
  func testASeekAsksForTheSegmentTheServerNamesNotAGuess() async throws {
    let service = UnevenSegmentsService()
    let (session, source) = try await start(service)

    async let video = source.firstSequence(for: .video, at: 179.63)
    async let audio = source.firstSequence(for: .audio, at: 179.63)
    let sequences = try await (video, audio)

    XCTAssertEqual(sequences.0, 37)
    XCTAssertEqual(sequences.1, 37)
    let reported = await session.bufferedRanges
    XCTAssertEqual(reported.map(\.startMS), [173_966, 173_966])
  }

  func testAGuessRemainsWhenTheServerCannotSay() async throws {
    let service = UnevenSegmentsService()
    let (_, source) = try await start(service)
    service.refusesWindows = true

    let sequence = try await source.firstSequence(for: .video, at: 179.63)

    XCTAssertEqual(sequence, 36)
  }

  private func start(
    _ service: UnevenSegmentsService
  ) async throws -> (LiveSABRPlaybackSession, LiveSABRSegmentSource) {
    let session = LiveSABRPlaybackSession(service: service, preparation: LiveSABRPlaybackSessionTests.preparation())
    _ = try await session.start()
    return (session, LiveSABRSegmentSource(session: session, service: service, audioOnly: false))
  }
}

private final class UnevenSegmentsService: RecoveryPlaybackService, @unchecked Sendable {
  var refusesWindows = false

  override func loadSABRSegments(
    sessionID: String, request: LiveSABRWindowRequest
  ) async throws -> LiveSABRWindowResponse {
    if refusesWindows { throw NetworkError.statusCode(500, "Unavailable") }
    let window = try await super.loadSABRSegments(sessionID: sessionID, request: request)
    guard request.playerTimeMS == 179_630 else { return window }
    func uneven(_ track: LiveSABRWindowTrack?) -> LiveSABRWindowTrack? {
      track.map { track in
        LiveSABRWindowTrack(
          mime: track.mime, initURL: track.initURL,
          segments: track.segments.map {
            LiveSABRWindowSegment(
              url: $0.url.replacingOccurrences(of: "/segment/1?", with: "/segment/37?"),
              startMS: 173_966, durationMS: 6_566
            )
          }
        )
      }
    }
    return LiveSABRWindowResponse(
      sessionID: window.sessionID, generation: window.generation, ready: true, retryAfterMS: nil, status: window.status,
      durationMS: window.durationMS, endOfStream: false, audio: uneven(window.audio), video: uneven(window.video),
      startTimeMS: window.startTimeMS, playerTimeMS: window.playerTimeMS, readerHeadMS: window.readerHeadMS,
      readerTailMS: window.readerTailMS, bufferedEdgeMS: window.bufferedEdgeMS, terminalError: nil,
      recoveryAction: nil, retryVideoItags: nil, live: nil
    )
  }
}
