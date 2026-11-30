import Foundation

// Only some servers keep live alerts: elsewhere these routes answer 404 and the app hides the controls.
extension LiveTwitchAccountServiceProtocol {
  func liveAlerts() async throws -> LiveTwitchLiveAlerts {
    throw NetworkError.statusCode(404, nil)
  }

  func setLiveAlerts(enabled: Bool) async throws {
    throw NetworkError.statusCode(404, nil)
  }

  func setLiveAlerts(login: String, enabled: Bool) async throws {
    throw NetworkError.statusCode(404, nil)
  }
}

extension LiveTwitchAccountService {
  func liveAlerts() async throws -> LiveTwitchLiveAlerts {
    try await apiClient.request(alertsEndpoint("/notifications/twitch-live", .get), as: LiveTwitchLiveAlerts.self)
  }

  func setLiveAlerts(enabled: Bool) async throws {
    _ = try await apiClient.requestData(
      alertsEndpoint("/notifications/twitch-live", .put, body: try APIEndpoint.jsonBody(["enabled": enabled]))
    )
  }

  func setLiveAlerts(login: String, enabled: Bool) async throws {
    let path = "/notifications/twitch-live/channels/\(LiveTwitchService.segment(login))"
    _ = try await apiClient.requestData(alertsEndpoint(path, .put, body: try APIEndpoint.jsonBody(["enabled": enabled])))
  }

  private func alertsEndpoint(_ path: String, _ method: HTTPMethod, body: Data? = nil) -> APIEndpoint {
    APIEndpoint(path: path, method: method, body: body, requiresAuth: true, retriesTransientFailures: false)
  }
}
