import UIKit

struct VideoService: Identifiable, Hashable {
  let id: Int
  let name: String
  let assetName: String?
  let systemImage: String
  var icon: UIImage?
  var iconPath: String?
  var urlHosts: [String] = []
  var searches = true
  var fillsHome = true

  var isPlugin: Bool { id >= LiveServerService.firstPluginID }

  static func supported(_ serviceIDs: [Int]) -> [VideoService] {
    let officialServiceIDs: Set<Int> = [0, 5, 6]
    let unique = Array(
      Set(serviceIDs).intersection(officialServiceIDs)
    ).sorted()
    return unique.map(service)
  }

  static func service(for id: Int) -> VideoService {
    switch id {
    case 0:
      return VideoService(
        id: id,
        name: "YouTube",
        assetName: "ServiceYouTube",
        systemImage: "play.rectangle.fill"
      )
    case 5:
      return VideoService(
        id: id,
        name: "BiliBili",
        assetName: "ServiceBiliBili",
        systemImage: "play.tv.fill"
      )
    case 6:
      return VideoService(
        id: id,
        name: "NicoNico",
        assetName: "ServiceNicoNico",
        systemImage: "tv.fill"
      )
    default:
      return VideoService(
        id: id,
        name: "Service \(id)",
        assetName: nil,
        systemImage: "puzzlepiece.extension.fill"
      )
    }
  }
}

extension VideoService {
  init(plugin: LiveServerService) {
    self.init(
      id: plugin.id,
      name: plugin.name,
      assetName: nil,
      systemImage: "puzzlepiece.extension.fill",
      iconPath: plugin.icon.flatMap { $0.isEmpty ? nil : $0 },
      urlHosts: plugin.urlHosts.map { $0.lowercased() },
      searches: plugin.capabilities.contains("search"),
      fillsHome: plugin.capabilities.contains("trending")
    )
  }

  static func hosting(_ url: String) -> VideoService? {
    let host = URL(string: url)?.host()?.lowercased() ?? ""
    if host.contains("youtube") || host.contains("youtu.be") { return service(for: 0) }
    if host.contains("bilibili") || host.contains("b23.tv") { return service(for: 5) }
    if host.contains("nicovideo") || host.contains("nico.ms") { return service(for: 6) }
    return nil
  }

  func hosts(_ url: URL) -> Bool {
    guard url.scheme?.lowercased() == "https" || url.scheme?.lowercased() == "http",
      let host = url.host()?.lowercased()
    else { return false }
    return urlHosts.contains { host == $0 || host.hasSuffix(".\($0)") }
  }
}
