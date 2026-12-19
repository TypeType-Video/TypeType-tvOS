import Foundation

extension LiveAuthenticatedAppView {
  @MainActor
  func applyDefaultLandingPage() async {
    guard !didApplyDefaultLandingPage else { return }
    didApplyDefaultLandingPage = true
    guard let settings = try? await coordinator.dependencies
      .settingsService.settings()
    else {
      return
    }
    coordinator.dependencies.playbackCoordinator.applySettings(settings)
    coordinator.dependencies.watchProgress.thresholdPercent = settings.watchedThresholdPercent ?? 0
    switch settings.defaultLandingPage {
    case "subscriptions":
      selectedTab.wrappedValue = .subscriptions
    case "history":
      openLibrary(.history)
    case "playlists":
      openLibrary(.playlists)
    case "watch-later":
      openLibrary(.watchLater)
    case "favorites":
      openLibrary(.favorites)
    case "downloads":
      openLibrary(.downloads)
    default:
      selectedTab.wrappedValue = .home
    }
  }

  private func openLibrary(_ section: LiveLibrarySection) {
    librarySection = libraryLayout.opening(section)
    selectedTab.wrappedValue = .library
  }
}
