import Foundation

protocol LiveHiddenPlaceServiceProtocol {
  func setHidden(_ hidden: Bool, videoURL: String, in place: LiveHiddenPlace) async throws
}

enum LiveHiddenPlaceError: LocalizedError {
  case unsupportedInstance

  var errorDescription: String? {
    String(localized: "This instance cannot hide videos yet. It needs an update.")
  }
}

final class LiveHiddenPlaceService: LiveHiddenPlaceServiceProtocol {
  private let apiClient: APIClient

  init(apiClient: APIClient) {
    self.apiClient = apiClient
  }

  func setHidden(_ hidden: Bool, videoURL: String, in place: LiveHiddenPlace) async throws {
    do {
      try await apiClient.request(
        APIEndpoint(
          path: "/hidden-videos",
          method: .put,
          body: try APIEndpoint.jsonBody(LiveHiddenPlacePayload(url: videoURL, place: place.rawValue, hidden: hidden)),
          requiresAuth: true
        )
      )
    } catch NetworkError.statusCode(404, _, _), NetworkError.statusCode(405, _, _) {
      throw LiveHiddenPlaceError.unsupportedInstance
    }
  }
}

private struct LiveHiddenPlacePayload: Encodable {
  let url: String
  let place: String
  let hidden: Bool
}
