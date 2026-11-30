import XCTest
@testable import TypeTypeIOS

final class LiveRemoteModelTests: XCTestCase {
  func testCommandsUseTheServerWords() throws {
    XCTAssertEqual(try json(.open(url: "https://example.test/v")), #"{"kind":"open","url":"https:\/\/example.test\/v"}"#)
    XCTAssertEqual(try json(.key(.volumeUp)), #"{"key":"volume_up","kind":"key"}"#)
    XCTAssertEqual(try json(.skip(milliseconds: -10_000)), #"{"kind":"skip","skipMs":-10000}"#)
    let seek = try JSONDecoder().decode(LiveRemoteCommand.self, from: Data(#"{"kind":"seek","positionMs":4200}"#.utf8))
    XCTAssertEqual(seek, .seek(positionMs: 4_200))
  }

  func testAStateWithAnUnknownScreenStillReads() throws {
    let state = try JSONDecoder().decode(
      LiveRemoteState.self, from: Data(#"{"deviceId":"tv-12345678","name":"Salon","screen":"theater"}"#.utf8)
    )
    XCTAssertEqual(state.screen, .home)
    XCTAssertEqual(state.name, "Salon")
    XCTAssertNil(state.video)
    XCTAssertFalse(state.playing)
  }

  private func json(_ command: LiveRemoteCommand) throws -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = .sortedKeys
    return String(decoding: try encoder.encode(command), as: UTF8.self)
  }
}

final class LiveRemoteStreamsTests: XCTestCase {
  func testATVConnectsThenReceivesItsCommands() async {
    let stream = "event: hello\ndata: {}\n\nevent: command\ndata: {\"kind\":\"key\",\"key\":\"ok\"}\n\n"
    let streams = LiveRemoteStreams(transport: RemoteTransportStub(bytes: Array(stream.utf8)), pause: { _ in throw CancellationError() })

    var events: [LiveRemoteLinkEvent] = []
    for await event in streams.commands(deviceID: "appletv-1", name: { "Salon" }) { events.append(event) }

    XCTAssertEqual(events, [.status(.connecting), .status(.connected), .command(.key(.ok))])
  }

  func testAServerWithoutTheHubStopsTheLinkForGood() async {
    let streams = LiveRemoteStreams(transport: RemoteTransportStub(status: 404), pause: { _ in })

    var events: [LiveRemoteLinkEvent] = []
    for await event in streams.commands(deviceID: "appletv-1", name: { "Salon" }) { events.append(event) }

    XCTAssertEqual(events, [.status(.connecting), .status(.unsupported)])
  }
}

private struct RemoteTransportStub: LiveRemoteTransport {
  var bytes: [UInt8] = []
  var status: Int?

  func openRemoteCommands(deviceID: String, name: String) async throws -> AsyncThrowingStream<UInt8, Error> {
    try open()
  }

  func openRemoteEvents(deviceID: String) async throws -> AsyncThrowingStream<UInt8, Error> {
    try open()
  }

  private func open() throws -> AsyncThrowingStream<UInt8, Error> {
    if let status { throw LiveChatRefused(status: status, retryAfter: nil) }
    let bytes = bytes
    return AsyncThrowingStream { continuation in
      bytes.forEach { continuation.yield($0) }
      continuation.finish()
    }
  }
}
