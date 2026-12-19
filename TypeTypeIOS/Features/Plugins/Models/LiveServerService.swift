import Foundation

struct LiveServerService: Decodable, Equatable, Identifiable {
  static let firstPluginID = 1_000

  let id: Int
  let name: String
  let kind: String
  let capabilities: [String]
  let urlHosts: [String]
  let icon: String?
  let available: Bool

  var isUsablePlugin: Bool {
    kind == "plugin" && available && id >= Self.firstPluginID && !name.isEmpty
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, kind, capabilities, urlHosts, icon, available
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    id = try values.decode(Int.self, forKey: .id)
    name = try values.decodeIfPresent(String.self, forKey: .name) ?? ""
    kind = try values.decodeIfPresent(String.self, forKey: .kind) ?? ""
    capabilities = try values.decodeIfPresent([String].self, forKey: .capabilities) ?? []
    urlHosts = try values.decodeIfPresent([String].self, forKey: .urlHosts) ?? []
    icon = try values.decodeIfPresent(String.self, forKey: .icon)
    available = try values.decodeIfPresent(Bool.self, forKey: .available) ?? false
  }
}
