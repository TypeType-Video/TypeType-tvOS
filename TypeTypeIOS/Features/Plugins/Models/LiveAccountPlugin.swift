import Foundation

struct LiveAccountPlugin: Decodable, Equatable, Identifiable {
  struct Field: Decodable, Equatable, Identifiable {
    enum Kind: String {
      case text, bool, secret
    }

    let key: String
    let label: String
    let description: String?
    let type: String
    let defaultValue: LivePluginValue?

    var id: String { key }
    var kind: Kind { Kind(rawValue: type) ?? .text }

    private enum CodingKeys: String, CodingKey {
      case key, label, description, type
      case defaultValue = "default"
    }
  }

  let id: String
  let name: String
  let description: String
  let tier: String
  let icon: String?
  let fields: [Field]
  let enabled: Bool
  let canStoreSecrets: Bool
  private let fetch: [String]
  private let sockets: [String]
  private let values: [String: LivePluginValue]
  private let secretsSet: [String: Bool]

  var isOfficial: Bool { tier == "official" }
  var hosts: [String] { Set(fetch + sockets).sorted() }
  var hasSecrets: Bool { fields.contains { $0.kind == .secret } }

  func value(of field: Field) -> LivePluginValue? {
    values[field.key] ?? field.defaultValue
  }

  func storesSecret(_ field: Field) -> Bool {
    secretsSet[field.key] == true
  }

  private enum CodingKeys: String, CodingKey {
    case id, name, description, tier, icon, fields, enabled, canStoreSecrets, fetch, sockets, values, secretsSet
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(String.self, forKey: .id)
    name = try container.decodeIfPresent(String.self, forKey: .name) ?? id
    description = try container.decodeIfPresent(String.self, forKey: .description) ?? ""
    tier = try container.decodeIfPresent(String.self, forKey: .tier) ?? ""
    icon = try container.decodeIfPresent(String.self, forKey: .icon)
    fields = try container.decodeIfPresent([Field].self, forKey: .fields) ?? []
    enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
    canStoreSecrets = try container.decodeIfPresent(Bool.self, forKey: .canStoreSecrets) ?? false
    fetch = try container.decodeIfPresent([String].self, forKey: .fetch) ?? []
    sockets = try container.decodeIfPresent([String].self, forKey: .sockets) ?? []
    values = try container.decodeIfPresent([String: LivePluginValue].self, forKey: .values) ?? [:]
    secretsSet = try container.decodeIfPresent([String: Bool].self, forKey: .secretsSet) ?? [:]
  }
}

enum LivePluginValue: Codable, Equatable {
  case text(String)
  case bool(Bool)
  case none

  var text: String {
    if case let .text(value) = self { return value }
    return ""
  }

  init(from decoder: Decoder) throws {
    let value = try decoder.singleValueContainer()
    if let bool = try? value.decode(Bool.self) {
      self = .bool(bool)
    } else if let text = try? value.decode(String.self) {
      self = .text(text)
    } else if let list = try? value.decode([String].self) {
      self = .text(list.joined(separator: ", "))
    } else if let number = try? value.decode(Double.self) {
      self = .text(number.formatted(.number.grouping(.never)))
    } else {
      self = .none
    }
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.singleValueContainer()
    switch self {
    case let .text(value): try container.encode(value)
    case let .bool(value): try container.encode(value)
    case .none: try container.encodeNil()
    }
  }
}

struct LiveAccountPluginChange: Encodable, Equatable {
  var settings: [String: LivePluginValue]?
  var secrets: [String: LivePluginValue]?
  var acknowledged: Bool?
}
