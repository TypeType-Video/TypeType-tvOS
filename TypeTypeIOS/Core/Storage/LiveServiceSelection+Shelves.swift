import Foundation

extension LiveServiceSelection {
  // Home rows always asked the three built-in services, whatever the instance lists: only the viewer's choice removes one.
  func shownOnShelves() async -> [VideoService] {
    await refreshPlugins()
    let kept = Set(homeServices.map(\.id))
    let left = Set(homeCandidates.map(\.id)).subtracting(kept)
    return LiveShelfHomeLoader.builtIns.filter { !left.contains($0.id) } + homeServices.filter(\.isPlugin)
  }
}
