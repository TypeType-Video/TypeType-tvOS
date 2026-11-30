import Foundation

protocol LiveRemoteServiceProtocol {
  func devices() async throws -> [LiveRemoteState]
  func send(_ command: LiveRemoteCommand, to deviceID: String) async throws
  func publish(_ state: LiveRemoteState) async throws
}

struct LiveRemoteService: LiveRemoteServiceProtocol {
  let apiClient: APIClient

  // Only the Go server keeps a remote hub: elsewhere the list answers 404 and the remote stays hidden.
  func devices() async throws -> [LiveRemoteState] {
    do {
      return try await apiClient.request(endpoint("/remote/devices", .get), as: [LiveRemoteState].self)
    } catch let NetworkError.statusCode(status, _, _) where status == 404 || status == 405 {
      throw LiveRemoteFailure.unsupported
    }
  }

  func send(_ command: LiveRemoteCommand, to deviceID: String) async throws {
    let path = "/remote/devices/\(LiveTwitchService.segment(deviceID))/commands"
    do {
      _ = try await apiClient.requestData(endpoint(path, .post, body: try APIEndpoint.jsonBody(command)))
    } catch let NetworkError.statusCode(status, _, _) {
      switch status {
      case 404: throw LiveRemoteFailure.offline
      case 429: throw LiveRemoteFailure.tooFast
      default: throw LiveRemoteFailure.refused
      }
    }
  }

  func publish(_ state: LiveRemoteState) async throws {
    _ = try await apiClient.requestData(endpoint("/remote/tv/state", .post, body: try APIEndpoint.jsonBody(state)))
  }

  private func endpoint(_ path: String, _ method: HTTPMethod, body: Data? = nil) -> APIEndpoint {
    APIEndpoint(path: path, method: method, body: body, requiresAuth: true, retriesTransientFailures: false)
  }
}
