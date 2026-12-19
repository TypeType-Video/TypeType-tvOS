import Foundation

// One titled row of the recommender's page, with the videos of the page it lists.
struct HomeRecommendationRow: Decodable, Equatable, Identifiable {
  let id: String
  let title: String
  let reason: String
  var videoURLs: [String]

  // The same videos as the app's own "Continue watching".
  var isContinueWatching: Bool {
    reason == "continue"
  }

  init(id: String, title: String, reason: String, videoURLs: [String]) {
    self.id = id
    self.title = title
    self.reason = reason
    self.videoURLs = videoURLs
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
    reason = try container.decodeIfPresent(String.self, forKey: .reason) ?? ""
    videoURLs = try container.decodeIfPresent([String].self, forKey: .videoURLs) ?? []
  }

  private enum CodingKeys: String, CodingKey {
    case id, title, reason
    case videoURLs = "videoUrls"
  }

  // A row can go on over several pages: its new videos join the ones already there.
  static func merging(_ rows: [HomeRecommendationRow], with added: [HomeRecommendationRow]) -> [HomeRecommendationRow] {
    added.reduce(into: rows) { rows, row in
      if let index = rows.firstIndex(where: { $0.id == row.id }) {
        let known = Set(rows[index].videoURLs)
        rows[index].videoURLs += row.videoURLs.filter { !known.contains($0) }
      } else {
        rows.append(row)
      }
    }
  }
}
