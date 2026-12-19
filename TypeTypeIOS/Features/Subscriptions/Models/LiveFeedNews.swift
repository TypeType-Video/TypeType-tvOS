import Foundation

// Videos newer than the ones on screen, held back until the viewer asks for them.
struct LiveFeedNews: Equatable {
  let page: LiveSubscriptionFeedPage
  let videos: [LiveVideoItem]

  init?(newest page: LiveSubscriptionFeedPage, shown: [LiveVideoItem]) {
    let known = Set(shown.map(\.canonicalID))
    let candidates = LiveHomeViewModel.uniqueVisibleVideos(page.videos)
    // Past the last known video the unknown ones are older: they only moved up because others left the feed.
    let end = candidates.lastIndex { known.contains($0.canonicalID) } ?? candidates.endIndex
    videos = candidates[..<end].filter { !known.contains($0.canonicalID) }
    guard !videos.isEmpty else { return nil }
    self.page = page
  }

  // The whole first page is new: there may be more behind it.
  var hasMore: Bool {
    videos.count == page.videos.count && page.nextPage?.isEmpty == false
  }

  func title(count: Int) -> String {
    hasMore ? String(localized: "\(count)+ new videos") : String(localized: "\(count) new videos")
  }
}
