import Foundation

enum LiveInstancePage {
  static func youtubeSession(of serverURL: URL) -> URL? {
    guard var components = URLComponents(url: serverURL, resolvingAgainstBaseURL: false) else { return nil }
    var path = components.path
    if path.hasSuffix("/") { path.removeLast() }
    if path.hasSuffix("/api") { path.removeLast(4) }
    components.path = path + "/youtube-session"
    components.query = nil
    components.fragment = nil
    return components.url
  }
}
