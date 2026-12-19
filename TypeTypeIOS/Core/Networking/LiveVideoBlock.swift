import Foundation

// A video the provider refuses to everyone, or only plays with an account, and why.
struct LiveVideoBlock: Equatable, Sendable {
  enum Reason: String, Sendable {
    case ageRestricted = "age_restricted"
    case membersOnly = "members_only"
    case privateContent = "private_content"
    case region = "geographic_restriction"
    case paid = "paid_content"
    case unavailable = "content_unavailable"
    case liveNotStarted = "live_not_started"
    case premiere = "scheduled_premiere"
  }

  static let accountCode = "youtube_session_required"

  let reason: Reason
  var youtubeURL: URL?
  var needsYouTubeAccount = false

  init(reason: Reason, youtubeURL: URL? = nil, needsYouTubeAccount: Bool = false) {
    self.reason = reason
    self.youtubeURL = youtubeURL
    self.needsYouTubeAccount = needsYouTubeAccount
  }

  init?(status: Int, code: String?, data: Data) {
    guard (400..<500).contains(status),
      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let link = json["youtubeUrl"] as? String, let url = URL(string: link),
      url.scheme == "https", url.host == "www.youtube.com"
    else { return nil }
    let restriction = json["restriction"] as? String
    guard let reason = (restriction ?? code).flatMap(Reason.init) else { return nil }
    self.init(reason: reason, youtubeURL: url, needsYouTubeAccount: code == Self.accountCode)
  }

  // The other providers and older servers only send the code.
  init?(_ error: Error) {
    switch error as? NetworkError {
    case let .unavailable(block): self = block
    case let .statusCode(_, _, code):
      guard let reason = code.flatMap(Reason.init) else { return nil }
      self.init(reason: reason)
    default: return nil
    }
  }

  var isUpcoming: Bool { reason == .liveNotStarted || reason == .premiere }

  // Asking again only helps once the video has started or an account is connected.
  var offersRetry: Bool { isUpcoming || needsYouTubeAccount || youtubeURL == nil }

  // In a queue the next video plays instead, unless connecting an account is all that is missing.
  var isSkipped: Bool { !needsYouTubeAccount }

  var userError: LiveUserError { LiveUserError.classify(code: reason.rawValue, status: 403) }

  var message: String? {
    guard let message = userError.message, needsYouTubeAccount else { return userError.message }
    return message + " " + String(localized: "Connect a YouTube account to watch it here.")
  }
}
