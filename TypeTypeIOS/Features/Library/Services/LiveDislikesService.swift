import Foundation

protocol LiveDislikesServiceProtocol {
  func dislikedVideoURLs() async throws -> [String]
  func setDisliked(_ disliked: Bool, videoURL: String) async throws
}

enum LiveDislikesError: LocalizedError {
  case unsupportedInstance

  var errorDescription: String? {
    String(localized: "This instance cannot save dislikes yet. It needs an update.")
  }
}

final class LiveDislikesService: LiveDislikesServiceProtocol {
  private let apiClient: APIClient

  init(apiClient: APIClient) {
    self.apiClient = apiClient
  }

  func dislikedVideoURLs() async throws -> [String] {
    do {
      return try await apiClient.request(
        APIEndpoint(path: "/dislikes", method: .get, requiresAuth: true), as: [LiveDislikedVideo].self
      ).map(\.videoUrl)
    } catch NetworkError.statusCode(404, _, _), NetworkError.statusCode(405, _, _) {
      throw LiveDislikesError.unsupportedInstance
    }
  }

  func setDisliked(_ disliked: Bool, videoURL: String) async throws {
    do {
      try await apiClient.request(
        APIEndpoint(path: "/dislikes/\(videoURL)", method: disliked ? .post : .delete, requiresAuth: true)
      )
    } catch NetworkError.statusCode(404, _, _), NetworkError.statusCode(405, _, _) {
      if disliked { throw LiveDislikesError.unsupportedInstance }
    }
  }
}

private struct LiveDislikedVideo: Decodable {
  let videoUrl: String
}
