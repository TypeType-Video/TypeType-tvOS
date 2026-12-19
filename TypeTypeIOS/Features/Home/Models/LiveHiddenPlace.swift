import Foundation

enum LiveHiddenPlace: String, CaseIterable {
  case continueWatching = "continue"
  case subscriptions
}

extension LiveHiddenPlace {
  init?(shelfID: String) {
    switch shelfID {
    case "continue": self = .continueWatching
    case "subscriptions": self = .subscriptions
    default: return nil
    }
  }
}
