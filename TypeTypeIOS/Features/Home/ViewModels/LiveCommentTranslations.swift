import Foundation
import NaturalLanguage

// The original text stays one tap away, and a comment is translated once while its page is open.
@MainActor
final class LiveCommentTranslations: ObservableObject {
  enum State: Equatable {
    case loading
    case translated(String)
    case sameLanguage
    case failed
  }

  typealias Translate = (String) async throws -> String

  @Published private(set) var states: [String: State] = [:]
  @Published private(set) var requests = 0
  @Published private(set) var isUnavailable = false
  private var finished: [String: State] = [:]
  private var waiting: [LiveCommentItem] = []
  private let language: String

  init(language: String = LiveCommentTranslations.deviceLanguage) {
    self.language = language
  }

  nonisolated static var deviceLanguage: String {
    Locale.preferredLanguages.first ?? "en"
  }

  func state(of comment: LiveCommentItem) -> State? {
    states[comment.id]
  }

  func text(of comment: LiveCommentItem) -> String {
    if case let .translated(text)? = states[comment.id] { return text }
    return comment.displayText
  }

  // Emojis, links and timestamps have nothing to translate, and neither has a comment already in the device's language.
  func offers(_ comment: LiveCommentItem) -> Bool {
    guard !isUnavailable, states[comment.id] != .sameLanguage else { return false }
    let text = comment.displayText.replacingOccurrences(of: #"https?://\S+"#, with: "", options: .regularExpression)
    guard text.contains(where: \.isLetter) else { return false }
    let recognizer = NLLanguageRecognizer()
    recognizer.processString(text)
    guard let spoken = recognizer.dominantLanguage, let code = Locale.Language(identifier: language).languageCode?.identifier
    else { return true }
    let isOwn = Locale.Language(identifier: spoken.rawValue).languageCode?.identifier == code
    return !isOwn || (recognizer.languageHypotheses(withMaximum: 1)[spoken] ?? 0) < Self.certainty
  }

  func toggle(_ comment: LiveCommentItem) {
    switch states[comment.id] {
    case .loading, .sameLanguage:
      return
    case .translated:
      states[comment.id] = nil
    case .failed, nil:
      if let known = finished[comment.id] {
        states[comment.id] = known
      } else {
        states[comment.id] = .loading
        waiting.append(comment)
        requests += 1
      }
    }
  }

  func drain(with translate: Translate) async {
    while let comment = waiting.first {
      defer { if !Task.isCancelled { waiting.removeAll { $0.id == comment.id } } }
      do {
        let text = try await translate(comment.displayText)
        let state = text == comment.displayText ? State.sameLanguage : .translated(text)
        finished[comment.id] = state
        states[comment.id] = state
      } catch NetworkError.statusCode(404, _, _) {
        isUnavailable = true
        states[comment.id] = nil
      } catch where Task.isCancelled {
        // The next drain takes this comment again: marking it here would show an error nobody caused.
        return
      } catch {
        AppLogger.network.failure("Translating a comment", error)
        states[comment.id] = .failed
      }
    }
  }

  func handOver() -> String? {
    guard let comment = waiting.first else { return nil }
    waiting = []
    states[comment.id] = nil
    return comment.displayText
  }

  private static let certainty = 0.8
}
