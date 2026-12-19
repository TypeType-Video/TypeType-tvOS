import SwiftUI

enum LiveLibrarySection: String, CaseIterable, Identifiable {
  case history, favorites, watchLater, playlists, downloads

  var id: String { rawValue }

  // The name of the section in the layout the account shares with the other clients.
  var layoutID: String {
    self == .watchLater ? "watch-later" : rawValue
  }

  init?(layoutID: String) {
    guard let section = Self.allCases.first(where: { $0.layoutID == layoutID }) else { return nil }
    self = section
  }

  var title: LocalizedStringKey {
    switch self {
    case .history: return "History"
    case .favorites: return "Liked videos"
    case .watchLater: return "Watch later"
    case .playlists: return "Playlists"
    case .downloads: return "Downloads"
    }
  }

  var systemImage: String {
    switch self {
    case .history: return "clock.arrow.circlepath"
    case .favorites: return "hand.thumbsup"
    case .watchLater: return "clock"
    case .playlists: return "rectangle.stack"
    case .downloads: return "arrow.down.circle"
    }
  }
}
