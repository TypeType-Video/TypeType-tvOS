import Foundation

struct LivePageOpinion: Equatable {
  let suits: Bool
  var reason: LivePageRefusalReason?
  var comment = ""
}

enum LivePageRefusalReason: String, CaseIterable, Identifiable {
  case repetitive
  case unrelated
  case old
  case missing

  var id: String { rawValue }

  var title: String {
    LiveAlgorithmLabels.reason(rawValue) ?? rawValue
  }
}
