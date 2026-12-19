import Foundation

extension LiveVideoHider {
  func hide(_ video: LiveVideoItem, from place: LiveHiddenPlace, toasts: LiveToastCenter) {
    Task {
      do {
        try await setHidden(true, video, in: place)
        toasts.show(LiveToast(
          title: place.hiddenMessage,
          action: LiveToastAction(
            title: place.undoTitle, systemImage: "arrow.uturn.backward"
          ) { [weak toasts] in
            guard let toasts else { return }
            self.putBack(video, in: place, toasts: toasts)
          }
        ))
      } catch {
        Self.report(error, toasts: toasts)
      }
    }
  }

  private func putBack(_ video: LiveVideoItem, in place: LiveHiddenPlace, toasts: LiveToastCenter) {
    Task {
      do {
        try await setHidden(false, video, in: place)
      } catch {
        Self.report(error, toasts: toasts)
      }
    }
  }

  private static func report(_ error: Error, toasts: LiveToastCenter) {
    toasts.show(
      String(localized: "The video was not changed"),
      detail: (error as? LocalizedError)?.errorDescription,
      tone: .failure
    )
  }
}

private extension LiveHiddenPlace {
  var undoTitle: String {
    switch self {
    case .continueWatching: String(localized: "Undo Remove")
    case .subscriptions: String(localized: "Undo Hide")
    }
  }

  var hiddenMessage: String {
    switch self {
    case .continueWatching: String(localized: "Removed from Continue watching")
    case .subscriptions: String(localized: "Hidden from Subscriptions")
    }
  }
}
