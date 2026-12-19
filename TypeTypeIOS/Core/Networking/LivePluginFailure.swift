import Foundation

struct LivePluginFailure: Equatable {
  let status: Int
  let code: String
  let plugin: String?

  private static let pluginCodes: Set<String> = [
    "plugin_timeout", "plugin_error", "plugin_invalid_output", "plugin_disabled", "plugin_bad_input", "plugin_unsupported",
  ]
  private static let siteCodes: Set<String> = ["upstream_unavailable", "upstream_not_found", "upstream_blocked"]

  // The site codes also come from routes without a plugin: only the plugin's name tells them apart.
  init?(status: Int, data: Data) {
    guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
      let code = json["code"] as? String
    else { return nil }
    let name = (json["plugin"] as? [String: Any])?["name"] as? String
    let plugin = name.flatMap { $0.isEmpty ? nil : $0 }
    guard Self.pluginCodes.contains(code) || (plugin != nil && Self.siteCodes.contains(code)) else { return nil }
    self.status = status
    self.code = code
    self.plugin = plugin
  }

  var message: String {
    let plugin = plugin ?? String(localized: "The plugin")
    switch code {
    case "plugin_timeout":
      return String(localized: "\(plugin) took too long to answer. Try again in a moment.")
    case "plugin_disabled":
      return String(localized: "\(plugin) is paused on this server after repeated failures. Try again later.")
    case "plugin_bad_input":
      return String(localized: "\(plugin) does not understand this link or request.")
    case "plugin_unsupported":
      return String(localized: "\(plugin) does not offer this.")
    case "upstream_unavailable":
      return String(localized: "The site \(plugin) reads from is not answering right now.")
    case "upstream_not_found":
      return String(localized: "This no longer exists on the site \(plugin) reads from.")
    case "upstream_blocked":
      return String(localized: "The site \(plugin) reads from refused the request.")
    default:
      return String(localized: "\(plugin) failed on this request. The problem is in the plugin, not in TypeType.")
    }
  }
}
