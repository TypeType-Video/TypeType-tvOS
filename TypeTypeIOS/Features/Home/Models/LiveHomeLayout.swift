import SwiftUI

enum LiveHomeLayout: String, CaseIterable, Identifiable {
  case grid
  case categories

  var id: String { rawValue }

  var title: LocalizedStringKey {
    switch self {
    case .grid: "As usual"
    case .categories: "By category"
    }
  }

  var symbol: String {
    switch self {
    case .grid: "rectangle.grid.1x2"
    case .categories: "rectangle.split.1x2"
    }
  }
}
