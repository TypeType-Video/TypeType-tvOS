import Foundation

struct LiveRecommendationShelf: Equatable, Identifiable {
  let id: String
  let title: String
  let reason: String
  let videos: [LiveVideoItem]
}

extension LiveHomeViewModel {
  var offersCategories: Bool {
    rows.contains { !$0.isContinueWatching && !$0.title.isEmpty }
  }

  func shelves(of videos: [LiveVideoItem]) -> [LiveRecommendationShelf] {
    let byURL = Dictionary(videos.map { ($0.url, $0) }, uniquingKeysWith: { first, _ in first })
    return rows.filter { !$0.isContinueWatching }.compactMap { row in
      let listed = row.videoURLs.compactMap { byURL[$0] }
      guard !listed.isEmpty else { return nil }
      return LiveRecommendationShelf(id: row.id, title: row.title, reason: row.reason, videos: listed)
    }
  }

  func prefetchThumbnails(for items: [LiveVideoItem]) {
    for item in items.prefix(8) {
      guard let url = LiveImageURLResolver.resolve(item.thumbnail) else { continue }
      Task.detached(priority: .utility) { [imagePipeline] in
        _ = await imagePipeline.image(for: url, maxPixelSize: 640)
      }
    }
  }
}
