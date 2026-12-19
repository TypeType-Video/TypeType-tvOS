import SwiftUI

private struct TVFocusTargetKey: EnvironmentKey {
  static let defaultValue: String? = nil
}

extension EnvironmentValues {
  var tvFocusTarget: String? {
    get { self[TVFocusTargetKey.self] }
    set { self[TVFocusTargetKey.self] = newValue }
  }
}

@MainActor
final class TVHiddenPlaceHold: ObservableObject {
  @Published private var held: [LiveHiddenPlace: Set<String>]?
  @Published private var target: [LiveHiddenPlace: String] = [:]
  private var release: Task<Void, Never>?

  func menuChanged(_ shown: Bool, hidden: LiveHiddenVideos, lists: [LiveHiddenPlace: [LiveVideoItem]]) {
    release?.cancel()
    target = [:]
    if shown {
      held = Dictionary(uniqueKeysWithValues: LiveHiddenPlace.allCases.map { ($0, hidden.hiddenIDs(in: $0)) })
      return
    }
    let neighbours = lists.reduce(into: [LiveHiddenPlace: String]()) { found, list in
      found[list.key] = Self.neighbour(of: visible(list.value, in: list.key, hidden: hidden)) { hidden.isHidden($0, in: list.key) }
    }
    release = Task { [weak self] in
      guard (try? await Task.sleep(for: .milliseconds(350))) != nil else { return }
      self?.target = neighbours
      guard (try? await Task.sleep(for: .milliseconds(350))) != nil else { return }
      self?.held = nil
    }
  }

  func visible(_ videos: [LiveVideoItem], in place: LiveHiddenPlace, hidden: LiveHiddenVideos) -> [LiveVideoItem] {
    guard let held else { return hidden.visible(videos, in: place) }
    return hidden.visible(videos).filter { held[place]?.contains($0.canonicalID) != true }
  }

  func focusTarget(in place: LiveHiddenPlace?) -> String? {
    place.flatMap { target[$0] }
  }

  private static func neighbour(of videos: [LiveVideoItem], isLeaving: (LiveVideoItem) -> Bool) -> String? {
    guard let index = videos.firstIndex(where: isLeaving) else { return nil }
    let stays = videos[index...].first { !isLeaving($0) } ?? videos[..<index].last
    return stays?.canonicalID
  }
}
