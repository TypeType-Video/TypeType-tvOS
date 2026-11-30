import Foundation

extension URLSessionLiveChatTransport: LiveRemoteTransport {
  func openRemoteCommands(deviceID: String, name: String) async throws -> AsyncThrowingStream<UInt8, Error> {
    try await remoteStream(
      path: "/remote/tv/commands",
      queryItems: [URLQueryItem(name: "deviceId", value: deviceID), URLQueryItem(name: "name", value: name)]
    )
  }

  func openRemoteEvents(deviceID: String) async throws -> AsyncThrowingStream<UInt8, Error> {
    try await remoteStream(path: "/remote/devices/\(LiveTwitchService.segment(deviceID))/events", queryItems: [])
  }

  private func remoteStream(path: String, queryItems: [URLQueryItem]) async throws -> AsyncThrowingStream<UInt8, Error> {
    try DebugNetworkOutage.check()
    var request = try client.makeURLRequest(
      APIEndpoint(path: path, method: .get, queryItems: queryItems, requiresAuth: true, timeoutInterval: Self.idleTimeout)
    )
    request.setValue("text/event-stream, application/json", forHTTPHeaderField: "Accept")
    return try await stream(for: request)
  }
}
