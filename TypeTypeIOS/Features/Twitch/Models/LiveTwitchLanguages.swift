import Foundation

// Twitch's own language list: the live service refuses any other code with a 400.
enum LiveTwitchLanguages {
  static let storageKey = "live.twitch.languages"
  static let codes = [
    "AR", "ASL", "BG", "CA", "CS", "DA", "DE", "EL", "EN", "ES", "FI", "FR", "HI", "HU", "ID", "IT", "JA", "KO", "MS",
    "NL", "NO", "PL", "PT", "RO", "RU", "SK", "SV", "TH", "TL", "TR", "UK", "VI", "ZH", "ZH_HK", "OTHER",
  ]

  static func chosen(_ stored: String) -> [String] {
    let picked = Set(stored.split(separator: ",").map(String.init))
    return codes.filter(picked.contains)
  }

  static func toggling(_ code: String, in stored: String) -> String {
    var picked = Set(chosen(stored))
    if picked.contains(code) { picked.remove(code) } else { picked.insert(code) }
    return codes.filter(picked.contains).joined(separator: ",")
  }

  static func query(_ stored: String) -> String? {
    let picked = chosen(stored)
    return picked.isEmpty ? nil : picked.joined(separator: ",").lowercased()
  }

  static var current: String? {
    query(UserDefaults.standard.string(forKey: storageKey) ?? "")
  }

  static func label(_ code: String, locale: Locale = .current) -> String {
    if code == "OTHER" { return String(localized: "Other languages") }
    let tag = code == "ASL" ? "ase" : code.replacingOccurrences(of: "_", with: "-")
    guard let name = locale.localizedString(forIdentifier: tag), name.lowercased() != tag.lowercased() else { return code }
    return name.prefix(1).uppercased() + name.dropFirst()
  }

  static func sortedCodes(locale: Locale = .current) -> [String] {
    codes.filter { $0 != "OTHER" }.sorted { label($0, locale: locale).localizedCompare(label($1, locale: locale)) == .orderedAscending }
      + ["OTHER"]
  }

  static func summary(_ stored: String) -> String {
    let picked = chosen(stored)
    switch picked.count {
    case 0: return String(localized: "All languages")
    case 1: return label(picked[0])
    default: return String(localized: "\(picked.count) languages")
    }
  }
}
