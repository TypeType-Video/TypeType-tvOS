import Foundation

protocol LiveAccountPluginsServiceProtocol {
  func plugins() async throws -> [LiveAccountPlugin]
  func save(id: String, change: LiveAccountPluginChange) async throws
  func turnOff(id: String) async throws
}

final class LiveAccountPluginsService: LiveAccountPluginsServiceProtocol {
  private let apiClient: APIClient

  init(apiClient: APIClient) {
    self.apiClient = apiClient
  }

  func plugins() async throws -> [LiveAccountPlugin] {
    try await apiClient.request(
      APIEndpoint(path: "/plugins/account", method: .get, requiresAuth: true),
      as: [LiveAccountPlugin].self
    )
  }

  func save(id: String, change: LiveAccountPluginChange) async throws {
    try await apiClient.request(
      APIEndpoint(path: path(id), method: .put, body: try APIEndpoint.jsonBody(change), requiresAuth: true)
    )
  }

  func turnOff(id: String) async throws {
    try await apiClient.request(APIEndpoint(path: path(id), method: .delete, requiresAuth: true))
  }

  private func path(_ id: String) -> String {
    "/plugins/account/\(id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(["/"])) ?? id)"
  }
}
