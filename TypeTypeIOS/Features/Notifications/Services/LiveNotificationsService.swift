import Foundation

protocol LiveNotificationsServiceProtocol {
  func unreadCount() async throws -> Int
  func notifications(
    page: Int,
    limit: Int
  ) async throws -> LiveNotificationsPage
  func markAllRead() async throws -> LiveNotificationsReadResult
  func markRead(notificationID: String) async throws ->
    LiveNotificationsReadResult
}

final class LiveNotificationsService: LiveNotificationsServiceProtocol {
  private let apiClient: APIClient

  init(apiClient: APIClient) {
    self.apiClient = apiClient
  }

  func unreadCount() async throws -> Int {
    let response = try await apiClient.request(
      endpoint("/notifications/unread-count", .get, queryItems: [Self.includeTwitchLive]),
      as: LiveUnreadNotifications.self
    )
    return response.unreadCount
  }

  func notifications(
    page: Int,
    limit: Int = 20
  ) async throws -> LiveNotificationsPage {
    try await apiClient.request(
      APIEndpoint(
        path: "/notifications",
        method: .get,
        queryItems: [
          URLQueryItem(name: "page", value: String(page)),
          URLQueryItem(name: "limit", value: String(limit)),
          Self.includeTwitchLive,
        ],
        requiresAuth: true
      ),
      as: LiveNotificationsPage.self
    )
  }

  func markAllRead() async throws -> LiveNotificationsReadResult {
    try await apiClient.request(
      endpoint("/notifications/read-all", .post, queryItems: [Self.includeTwitchLive]),
      as: LiveNotificationsReadResult.self
    )
  }

  func markRead(
    notificationID: String
  ) async throws -> LiveNotificationsReadResult {
    try await apiClient.request(
      endpoint(
        "/notifications/\(notificationID)/read",
        .post,
        queryItems: [Self.includeTwitchLive]
      ),
      as: LiveNotificationsReadResult.self
    )
  }

  // Servers with Twitch live alerts list them only when asked; the others ignore the parameter.
  private static let includeTwitchLive = URLQueryItem(name: "include", value: LiveNotification.twitchLiveType)

  private func endpoint(
    _ path: String,
    _ method: HTTPMethod,
    queryItems: [URLQueryItem] = []
  ) -> APIEndpoint {
    APIEndpoint(
      path: path,
      method: method,
      queryItems: queryItems,
      requiresAuth: true
    )
  }
}
