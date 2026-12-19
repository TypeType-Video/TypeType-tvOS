import Foundation

protocol LiveLibraryLayoutServiceProtocol {
  // Nil when the server has no layouts to keep.
  func items() async throws -> [LiveLibraryLayoutItem]?
  func save(_ items: [LiveLibraryLayoutItem]) async throws
}

struct LiveLibraryLayoutService: LiveLibraryLayoutServiceProtocol {
  private struct Document: Codable {
    let items: [LiveLibraryLayoutItem]
  }

  let apiClient: APIClient

  func items() async throws -> [LiveLibraryLayoutItem]? {
    do {
      return try await apiClient.request(endpoint(.get), as: Document.self).items
    } catch let NetworkError.statusCode(status, _, _) where status == 404 || status == 405 {
      return nil
    }
  }

  func save(_ items: [LiveLibraryLayoutItem]) async throws {
    let body = try APIEndpoint.jsonBody(Document(items: items))
    _ = try await apiClient.requestData(endpoint(.put, body: body))
  }

  private func endpoint(_ method: HTTPMethod, body: Data? = nil) -> APIEndpoint {
    APIEndpoint(path: "/settings/layouts/library", method: method, body: body, requiresAuth: true)
  }
}
