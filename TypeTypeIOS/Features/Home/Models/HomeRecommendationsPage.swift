import Foundation

struct HomeRecommendationsPage: Decodable, Equatable {
  let items: [LiveVideoItem]
  let nextCursor: String?
  let hasMore: Bool
  var rows: [HomeRecommendationRow]? = nil
  // While the account's page is being built the items are picked without its taste.
  var preparing: Bool? = nil

  // Rows come only with a page the recommender built; the standard page has none and takes no feedback.
  var comesFromRecommender: Bool {
    rows != nil
  }

  // Left out: videos the page only lists as started. "Continue watching" shows them, or the account hides them.
  var suggestions: [LiveVideoItem] {
    guard let rows else { return items }
    let started = Set(rows.filter(\.isContinueWatching).flatMap(\.videoURLs))
    let suggested = Set(rows.filter { !$0.isContinueWatching }.flatMap(\.videoURLs))
    return items.filter { !started.contains($0.url) || suggested.contains($0.url) }
  }

  var isPreparing: Bool {
    preparing == true
  }
}
