import Foundation

// A video whose progress is still loading stays out: showing it and removing it a moment later makes the grid jump
// and keeps the end of the page in view, which loads the next page again and again.
extension LiveSubscriptionsViewModel {
  func shown(_ videos: [LiveVideoItem]) -> [LiveVideoItem] {
    guard hidesWatched == true, let watchProgress else { return videos }
    return videos.filter { $0.isLive || (!watchProgress.isPending($0) && !watchProgress.isWatched($0)) }
  }

  // Read before the videos are shown, so a watched video never appears for a moment and then leaves.
  func refreshWatchedSettings() async {
    guard let settingsService, let settings = try? await settingsService.settings() else { return }
    hidesWatched = settings.hideWatchedSubscriptionVideos
    watchProgress?.thresholdPercent = settings.watchedThresholdPercent ?? 0
  }

  // A page that shows nothing new stops the automatic loading: the "Load more" button takes over.
  func pauseIfNothingShowed(since shownBefore: Int) {
    if hidesWatched == true, visibleVideos.count == shownBefore, canLoadMore { autoLoadPaused = true }
  }

  func resumeLoading() async {
    autoLoadPaused = false
    await loadMore()
  }

  func setHidesWatched(_ hides: Bool) async {
    guard let settingsService else { return }
    let before = hidesWatched
    hidesWatched = hides
    autoLoadPaused = false
    do {
      var settings = try await settingsService.settings()
      settings.hideWatchedSubscriptionVideos = hides
      _ = try await settingsService.update(settings)
    } catch {
      hidesWatched = before
    }
  }
}
