import Foundation

struct LiveHomeServiceChoice {
  private static let key = "live.hidden-home-services"

  private let defaults: UserDefaults

  init(defaults: UserDefaults) {
    self.defaults = defaults
  }

  func hiddenIDs(serverID: String) -> Set<Int> {
    Set(saved[serverID] ?? [])
  }

  func save(_ hidden: Set<Int>, serverID: String) {
    var all = saved
    all[serverID] = hidden.isEmpty ? nil : hidden.sorted()
    defaults.set(all, forKey: Self.key)
  }

  private var saved: [String: [Int]] {
    defaults.dictionary(forKey: Self.key) as? [String: [Int]] ?? [:]
  }
}
