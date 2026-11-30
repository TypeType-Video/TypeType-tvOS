import Foundation

enum LiveReactionKind: String {
  case loading
  case error
  case membersOnly = "members_only"

  var names: [String] { (1...3).map { "reaction_\(rawValue)_\($0)" } }
}

// A screen draws one reaction when it appears, never the one shown last for that kind, as on the web and Android.
@MainActor
final class LiveReactionPicker {
  private var lastShown: [LiveReactionKind: String] = [:]

  func pick(_ kind: LiveReactionKind) -> String {
    let choices = kind.names.filter { $0 != lastShown[kind] }
    let name = choices.randomElement() ?? kind.names[0]
    lastShown[kind] = name
    return name
  }
}
