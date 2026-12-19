import Foundation

extension LiveSubscriptionsService {
  func feed(
    nextPage: String?,
    filter: LiveSubscriptionFilter,
    onWait: (LiveFeedWait?) async throws -> Void
  ) async throws -> LiveSubscriptionFeedPage {
    if filter == .shorts { return try await shorts(page: nextPage) }
    let endpoint = Self.feedEndpoint(nextPage: nextPage, filter: filter)
    for _ in 0..<Self.maxPreparingResponses {
      try Task.checkCancellation()
      let data = try await apiClient.requestData(endpoint)
      if let page = try? decoder.decode(LiveSubscriptionFeedPage.self, from: data) { return page }
      guard let preparing = try? decoder.decode(LiveSubscriptionFeedPreparing.self, from: data),
            preparing.code == "subscription_feed_preparing"
      else { throw NetworkError.decoding }
      try await onWait(preparing.progress)
      try await Task.sleep(for: .milliseconds(min(max(preparing.retryAfterMilliseconds, 100), 5_000)))
    }
    throw NetworkError.transport
  }

  private static let maxPreparingResponses = 120

  private static func feedEndpoint(nextPage: String?, filter: LiveSubscriptionFilter) -> APIEndpoint {
    var queryItems = [URLQueryItem(name: "limit", value: "30")]
    if let nextPage, !nextPage.isEmpty { queryItems.append(URLQueryItem(name: "cursor", value: nextPage)) }
    switch filter {
    case .all, .shorts: break
    case .ungrouped: queryItems.append(URLQueryItem(name: "ungrouped", value: "true"))
    case let .group(id, _): queryItems.append(URLQueryItem(name: "groupId", value: id))
    }
    return APIEndpoint(
      path: "/subscriptions/feed", method: .get, queryItems: queryItems, requiresAuth: true, timeoutInterval: 90
    )
  }

  // Pages are numbered here, where the video feed hands out cursors.
  private func shorts(page: String?) async throws -> LiveSubscriptionFeedPage {
    let endpoint = APIEndpoint(
      path: "/subscriptions/shorts",
      method: .get,
      queryItems: [
        URLQueryItem(name: "page", value: page.flatMap(Int.init).map(String.init) ?? "0"),
        URLQueryItem(name: "limit", value: "30"),
        URLQueryItem(name: "blended", value: "true"),
      ],
      requiresAuth: true,
      timeoutInterval: 90
    )
    return try await apiClient.request(endpoint, as: LiveSubscriptionFeedPage.self)
  }
}
