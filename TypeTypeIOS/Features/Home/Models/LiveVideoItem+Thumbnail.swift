import Foundation

extension LiveVideoItem {
  // Shorts read from a channel feed come without any image.
  var youTubeThumbnail: URL? {
    guard let components = URLComponents(string: url), let host = components.host?.lowercased(),
      host == "youtube.com" || host.hasSuffix(".youtube.com")
    else { return nil }
    let parts = components.path.split(separator: "/")
    let videoID = parts.first == "shorts" ? parts.dropFirst().first.map(String.init) : components.queryItems?.first { $0.name == "v" }?.value
    guard let videoID, !videoID.isEmpty, videoID.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || "-_".contains($0)) }) else { return nil }
    return URL(string: "https://i.ytimg.com/vi/\(videoID)/hq720.jpg")
  }
}
