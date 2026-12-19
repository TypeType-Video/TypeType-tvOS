import Foundation

enum LiveSearchLink {
  static func destination(for input: String, serverURL: URL?, plugins: [VideoService] = []) -> LiveMediaLinkDestination? {
    url(from: input).flatMap { LiveMediaLinkResolver.destination(for: $0, serverURL: serverURL, plugins: plugins) }
  }

  static func shortLink(in input: String) -> URL? {
    url(from: input).flatMap { LiveShortLinkService.code(of: $0) == nil ? nil : $0 }
  }

  // Bare video IDs stay searches: any 11-letter word would otherwise open a video.
  static func url(from input: String) -> URL? {
    let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty, value.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else {
      return nil
    }
    if let url = URL(string: value), let scheme = url.scheme?.lowercased(),
      ["http", "https", "typetype"].contains(scheme) {
      return url
    }
    guard let host = value.split(separator: "/", maxSplits: 1).first,
      host.contains("."), !host.contains(":")
    else {
      return nil
    }
    return URL(string: "https://\(value)")
  }
}
