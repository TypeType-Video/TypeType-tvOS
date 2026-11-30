import Foundation

struct LiveTwitchLiveNotice: Decodable, Equatable {
  let streamID: String
  let login: String
  let category: String

  private enum CodingKeys: String, CodingKey {
    case streamID = "streamId"
    case login, category
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    streamID = try values.decodeIfPresent(String.self, forKey: .streamID) ?? ""
    login = try values.decode(String.self, forKey: .login)
    category = try values.decodeIfPresent(String.self, forKey: .category) ?? ""
  }
}

// Live alerts of the linked Twitch account: on or off, and the followed channels switched off one by one.
struct LiveTwitchLiveAlerts: Decodable, Equatable {
  var enabled: Bool
  var mutedChannels: [String]

  func notifies(_ login: String) -> Bool {
    enabled && !mutedChannels.contains(login.lowercased())
  }
}
