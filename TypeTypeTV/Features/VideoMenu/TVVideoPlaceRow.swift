import SwiftUI

private struct TVMenuPlaceKey: EnvironmentKey {
  static let defaultValue: LiveHiddenPlace? = nil
}

extension EnvironmentValues {
  var tvMenuPlace: LiveHiddenPlace? {
    get { self[TVMenuPlaceKey.self] }
    set { self[TVMenuPlaceKey.self] = newValue }
  }
}

struct TVVideoPlaceRow: View {
  let video: LiveVideoItem
  let place: LiveHiddenPlace
  let hider: LiveVideoHider
  @ObservedObject var hidden: LiveHiddenVideos
  @State private var saving = false
  @State private var failure: String?

  var body: some View {
    let isHidden = hidden.isHidden(video, in: place)
    Button { change(to: !isHidden) } label: {
      Label(Self.title(place, isHidden: isHidden), systemImage: isHidden ? "arrow.uturn.backward" : "eye.slash")
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .buttonStyle(.tvPill)
    .accessibilityIdentifier("tv.menu.place")
    if let failure {
      Text(verbatim: failure).font(TVType.meta).foregroundStyle(TVPalette.accent)
    }
  }

  private func change(to isHidden: Bool) {
    guard !saving else { return }
    saving = true
    failure = nil
    Task {
      do {
        try await hider.setHidden(isHidden, video, in: place)
      } catch {
        failure = error.localizedDescription
      }
      saving = false
    }
  }

  private static func title(_ place: LiveHiddenPlace, isHidden: Bool) -> LocalizedStringKey {
    switch (place, isHidden) {
    case (.continueWatching, false): "Remove from Continue watching"
    case (.continueWatching, true): "Put back in Continue watching"
    case (.subscriptions, false): "Hide from Subscriptions"
    case (.subscriptions, true): "Show in Subscriptions again"
    }
  }
}
