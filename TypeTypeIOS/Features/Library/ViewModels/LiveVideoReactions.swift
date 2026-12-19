import Combine
import Foundation

enum LiveVideoReaction: Equatable {
  case like
  case dislike
}

// One answer per video for the whole app: a like and a dislike replace each other, here as on the server.
@MainActor
final class LiveVideoReactions: ObservableObject {
  @Published private(set) var reactions: [String: LiveVideoReaction] = [:]
  @Published private(set) var offersDislike: Bool
  let likesChanged = PassthroughSubject<Void, Never>()

  private let library: LiveLibraryServiceProtocol
  private let dislikes: LiveDislikesServiceProtocol?
  private var pending: Set<String> = []
  private var revisions: [String: Int] = [:]
  private var session = 0

  init(library: LiveLibraryServiceProtocol, dislikes: LiveDislikesServiceProtocol?) {
    self.library = library
    self.dislikes = dislikes
    offersDislike = dislikes != nil
  }

  func load(_ videoURL: String) async throws {
    let session = session
    let revision = revisions[videoURL]
    async let liked = library.isFavorite(videoURL: videoURL)
    async let disliked = isDisliked(videoURL)
    let isLiked = try await liked
    let isDisliked = await disliked
    guard session == self.session else { return }
    // A tap made while the answer was on its way wins over it.
    guard revision == revisions[videoURL], !pending.contains(videoURL) else { return }
    reactions[videoURL] = isLiked ? .like : isDisliked ? .dislike : nil
  }

  func toggle(_ reaction: LiveVideoReaction, for videoURL: String) async throws {
    guard !pending.contains(videoURL) else { return }
    let before = reactions[videoURL]
    let after = before == reaction ? nil : reaction
    let session = session
    pending.insert(videoURL)
    revisions[videoURL, default: 0] += 1
    reactions[videoURL] = after
    defer { if session == self.session { pending.remove(videoURL) } }
    do {
      try await save(after, replacing: before, for: videoURL)
    } catch {
      if session == self.session { reactions[videoURL] = before }
      throw error
    }
    if session == self.session, before == .like || after == .like { likesChanged.send() }
  }

  func likeRemoved(_ videoURL: String) {
    revisions[videoURL, default: 0] += 1
    if reactions[videoURL] == .like { reactions[videoURL] = nil }
  }

  func clear() {
    session += 1
    reactions = [:]
    pending = []
    revisions = [:]
    offersDislike = dislikes != nil
  }

  // Missing dislikes never keep the like from showing.
  private func isDisliked(_ videoURL: String) async -> Bool {
    let session = session
    do {
      return try await dislikes?.dislikedVideoURLs().contains(videoURL) ?? false
    } catch {
      if error is LiveDislikesError, session == self.session { offersDislike = false }
      return false
    }
  }

  private func save(
    _ after: LiveVideoReaction?, replacing before: LiveVideoReaction?, for videoURL: String
  ) async throws {
    switch after {
    case .like:
      _ = try await library.addFavorite(videoURL: videoURL)
    case .dislike:
      guard let dislikes else { throw LiveDislikesError.unsupportedInstance }
      try await dislikes.setDisliked(true, videoURL: videoURL)
    case nil where before == .dislike:
      try await dislikes?.setDisliked(false, videoURL: videoURL)
    case nil:
      try await library.removeFavorite(videoURL: videoURL)
    }
  }
}
