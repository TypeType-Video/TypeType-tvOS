import Foundation

protocol LiveSubscriptionsServiceProtocol {
  func subscriptions() async throws -> [LiveSubscription]
  func feed(
    nextPage: String?,
    filter: LiveSubscriptionFilter
  ) async throws -> LiveSubscriptionFeedPage
  // Called on every answer that says the server is still reading the first feed. Throwing stops the wait.
  func feed(
    nextPage: String?,
    filter: LiveSubscriptionFilter,
    onWait: (LiveFeedWait?) async throws -> Void
  ) async throws -> LiveSubscriptionFeedPage
  func subscribe(
    channelURL: String,
    name: String,
  avatarURL: String
  ) async throws -> LiveSubscription
  func unsubscribe(channelURL: String) async throws
  func groups() async throws -> [LiveSubscriptionGroup]
  func memberships() async throws -> [LiveSubscriptionGroupMembership]
  func memberships(channelURLs: [String]) async throws -> [LiveSubscriptionGroupMembership]
  func createGroup(name: String) async throws -> LiveSubscriptionGroup
  func renameGroup(id: String, name: String) async throws
  func setGroup(id: String, hiddenFromAll: Bool) async throws
  func deleteGroup(id: String) async throws
  func addChannels(_ channelURLs: [String], toGroup id: String) async throws
  func removeChannel(_ channelURL: String, fromGroup id: String) async throws
}

extension LiveSubscriptionsServiceProtocol {
  func feed(
    nextPage: String?,
    filter: LiveSubscriptionFilter,
    onWait: (LiveFeedWait?) async throws -> Void
  ) async throws -> LiveSubscriptionFeedPage {
    try await feed(nextPage: nextPage, filter: filter)
  }

  func feed(
    nextPage: String?,
    filter: LiveSubscriptionFilter
  ) async throws -> LiveSubscriptionFeedPage {
    LiveSubscriptionFeedPage(
      videos: [],
      nextPage: nil,
      generation: nil,
      generatedAt: nil,
      refreshing: false
    )
  }

  func groups() async throws -> [LiveSubscriptionGroup] { [] }

  func memberships() async throws -> [
    LiveSubscriptionGroupMembership
  ] { [] }

  func memberships(channelURLs: [String]) async throws -> [LiveSubscriptionGroupMembership] {
    try await memberships().filter { channelURLs.contains($0.channelURL) }
  }

  func createGroup(name: String) async throws -> LiveSubscriptionGroup {
    LiveSubscriptionGroup(
      id: UUID().uuidString,
      name: name,
      channelCount: 0,
      createdAt: 0,
      updatedAt: 0
    )
  }

  func renameGroup(id: String, name: String) async throws {}
  func setGroup(id: String, hiddenFromAll: Bool) async throws {}
  func deleteGroup(id: String) async throws {}

  func addChannels(
    _ channelURLs: [String],
    toGroup id: String
  ) async throws {}

  func removeChannel(
    _ channelURL: String,
    fromGroup id: String
  ) async throws {}
}

final class LiveSubscriptionsService:
  LiveSubscriptionsServiceProtocol {
  let apiClient: APIClient
  let decoder = JSONDecoder()

  init(apiClient: APIClient) {
    self.apiClient = apiClient
  }

  func subscriptions() async throws -> [LiveSubscription] {
    try await apiClient.request(
      APIEndpoint(
        path: "/subscriptions",
        method: .get,
        requiresAuth: true
      ),
      as: [LiveSubscription].self
    )
  }

  func feed(
    nextPage: String? = nil,
    filter: LiveSubscriptionFilter = .all
  ) async throws -> LiveSubscriptionFeedPage {
    try await feed(nextPage: nextPage, filter: filter) { _ in }
  }

  func subscribe(
    channelURL: String,
    name: String,
    avatarURL: String
  ) async throws -> LiveSubscription {
    try await apiClient.request(
      APIEndpoint(
        path: "/subscriptions",
        method: .post,
        body: try APIEndpoint.jsonBody(
          LiveSubscriptionPayload(
            channelURL: channelURL,
            name: name,
            avatarURL: avatarURL
          )
        ),
        requiresAuth: true
      ),
      as: LiveSubscription.self
    )
  }

  func unsubscribe(channelURL: String) async throws {
    do {
      try await apiClient.request(
        APIEndpoint(
          path: "/subscriptions",
          method: .delete,
          queryItems: [
            URLQueryItem(name: "url", value: channelURL),
          ],
          requiresAuth: true
        )
      )
    } catch let error as NetworkError {
      guard case .statusCode(404, _, _) = error else { throw error }
    }
  }
}
