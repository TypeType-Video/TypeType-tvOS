import Foundation

struct HomeRecommendationsPage: Decodable, Equatable {
  struct Row: Decodable, Equatable {
    let id: String
  }

  let items: [LiveVideoItem]
  let nextCursor: String?
  let hasMore: Bool
  var rows: [Row]? = nil
  // While the account's page is being built the items are picked without its taste.
  var preparing: Bool? = nil

  // Rows come only with a page the recommender built; the standard page has none and takes no feedback.
  var comesFromRecommender: Bool {
    rows != nil
  }

  var isPreparing: Bool {
    preparing == true
  }
}
