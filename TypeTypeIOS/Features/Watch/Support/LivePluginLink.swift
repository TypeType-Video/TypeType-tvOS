import Foundation

// Plugin videos keep their own address in TypeType links, only without "https://": watch?v=framatube.org/w/eJnnfc8qq5.
enum LivePluginLink {
  private static let pattern = #"^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+(:[0-9]{1,5})?/\S+$"#

  static func watchParameter(for sourceURL: String) -> String? {
    let prefix = "https://"
    guard sourceURL.hasPrefix(prefix), let host = URL(string: sourceURL)?.host(), !isBuiltIn(host) else { return nil }
    let value = String(sourceURL.dropFirst(prefix.count))
    return matches(value) ? value : nil
  }

  static func sourceURL(from parameter: String) -> URL? {
    let value = parameter.trimmingCharacters(in: .whitespacesAndNewlines)
    let address = matches(value) ? "https://\(value)" : value
    guard let url = URL(string: address), url.scheme?.lowercased() == "https", url.path.count > 1,
      let host = url.host(), !isBuiltIn(host)
    else { return nil }
    return url
  }

  static func isBuiltIn(_ host: String) -> Bool {
    let host = host.lowercased()
    return ["youtube.com", "youtube-nocookie.com", "youtu.be", "nicovideo.jp", "nico.ms", "bilibili.com", "b23.tv", "twitch.tv"]
      .contains { host == $0 || host.hasSuffix(".\($0)") }
  }

  private static func matches(_ value: String) -> Bool {
    value.range(of: pattern, options: .regularExpression) != nil
  }
}
