import Foundation

protocol LiveRecommenderFeedbackServiceProtocol {
  func refuse(_ video: LiveVideoItem, reason: LiveRefusalReason?) async throws -> String
  func withdraw(id: String) async throws
  func ratePage(_ opinion: LivePageOpinion) async throws
}

final class LiveRecommenderFeedbackService: LiveRecommenderFeedbackServiceProtocol {
  private let apiClient: APIClient

  init(apiClient: APIClient) {
    self.apiClient = apiClient
  }

  func refuse(_ video: LiveVideoItem, reason: LiveRefusalReason?) async throws -> String {
    let payload = LiveRecommenderFeedbackPayload(
      kind: "video",
      verdict: "not_for_me",
      videoUrl: video.url,
      reason: reason?.rawValue,
      title: video.title.isEmpty ? nil : String(video.title.prefix(300)),
      channelName: video.uploaderName.isEmpty ? nil : String(video.uploaderName.prefix(300)),
      thumbnailUrl: video.thumbnailURL.isEmpty || video.thumbnailURL.count > 500 ? nil : video.thumbnailURL
    )
    return try await send(payload)
  }

  func ratePage(_ opinion: LivePageOpinion) async throws {
    _ = try await send(LiveRecommenderFeedbackPayload(
      kind: "page",
      verdict: opinion.suits ? "good" : "bad",
      reason: opinion.reason?.rawValue,
      comment: opinion.comment.isEmpty ? nil : String(opinion.comment.prefix(1_000))
    ))
  }

  private func send(_ payload: LiveRecommenderFeedbackPayload) async throws -> String {
    try await apiClient.request(
      APIEndpoint(
        path: "/recommendations/feedback",
        method: .post,
        body: try APIEndpoint.jsonBody(payload),
        requiresAuth: true
      ),
      as: LiveRecommenderFeedbackEntry.self
    ).id
  }

  func withdraw(id: String) async throws {
    let encoded = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(["/"])) ?? id
    do {
      try await apiClient.request(
        APIEndpoint(path: "/recommendations/feedback/\(encoded)", method: .delete, requiresAuth: true)
      )
    } catch NetworkError.statusCode(404, _, _) {
      return
    }
  }
}

private struct LiveRecommenderFeedbackPayload: Encodable {
  let kind: String
  let verdict: String
  var videoUrl: String?
  var reason: String?
  var comment: String?
  var title: String?
  var channelName: String?
  var thumbnailUrl: String?
}

private struct LiveRecommenderFeedbackEntry: Decodable {
  let id: String
}

enum LiveRefusalReason: String, CaseIterable, Identifiable {
  case seen
  case channel
  case topic
  case other

  var id: String { rawValue }

  var title: LocalizedStringResource {
    switch self {
    case .seen: "Already seen"
    case .channel: "Not this channel"
    case .topic: "Not this topic"
    case .other: "Other"
    }
  }
}
