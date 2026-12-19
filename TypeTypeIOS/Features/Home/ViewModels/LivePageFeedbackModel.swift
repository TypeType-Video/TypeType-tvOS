import Foundation

@MainActor
final class LivePageFeedbackModel: ObservableObject {
  enum State: Equatable {
    case asking
    case sending
    case thanked
  }

  @Published private(set) var state = State.asking
  @Published var reason: LivePageRefusalReason?
  @Published var comment = ""

  private let service: LiveRecommenderFeedbackServiceProtocol?

  init(service: LiveRecommenderFeedbackServiceProtocol?) {
    self.service = service
  }

  var isAvailable: Bool {
    service != nil
  }

  func send(suits: Bool) async -> String? {
    guard let service, state == .asking else { return nil }
    state = .sending
    let written = comment.trimmingCharacters(in: .whitespacesAndNewlines)
    do {
      try await service.ratePage(
        suits ? LivePageOpinion(suits: true) : LivePageOpinion(suits: false, reason: reason, comment: written)
      )
      state = .thanked
      return nil
    } catch {
      state = .asking
      return (error as? LocalizedError)?.errorDescription ?? String(localized: "The action could not be completed.")
    }
  }

  // A new page is a new question.
  func reset() {
    guard state == .thanked else { return }
    state = .asking
    reason = nil
    comment = ""
  }
}
