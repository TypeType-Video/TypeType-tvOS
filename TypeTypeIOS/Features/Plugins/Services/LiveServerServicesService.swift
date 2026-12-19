import Foundation

protocol LiveServerServicesServiceProtocol {
  func services() async throws -> [LiveServerService]
}

final class LiveServerServicesService: LiveServerServicesServiceProtocol {
  private let apiClient: APIClient

  init(apiClient: APIClient) {
    self.apiClient = apiClient
  }

  // An instance from before plugins has no such route, and a web front in front of it can answer its own page.
  func services() async throws -> [LiveServerService] {
    do {
      return try await apiClient.request(
        APIEndpoint(path: "/services", method: .get, requiresAuth: true),
        as: [LiveServerService].self
      )
    } catch NetworkError.statusCode(404, _, _), NetworkError.statusCode(405, _, _), NetworkError.statusCode(501, _, _) {
      return []
    } catch NetworkError.decoding {
      return []
    }
  }
}
