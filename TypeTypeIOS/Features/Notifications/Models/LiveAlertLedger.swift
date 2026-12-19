import Foundation

// What an account was already alerted about. Ids decide, not a date mark: a video carries its publish date and a live
// the time the server noticed it, so one can arrive after a newer one of the other kind.
struct LiveAlertLedger: Codable, Equatable {
  static let capacity = 300
  static let perCheck = 5
  // How late the server may discover an item, yet still worth an alert.
  static let lateArrival: Int64 = 12 * 60 * 60 * 1_000

  private(set) var known: [String]
  private(set) var checkedAt: Int64

  init(baseline items: [LiveNotification], now: Int64) {
    known = items.prefix(Self.capacity).map(\.id)
    checkedAt = now
  }

  // Oldest first. The returned items count as known from here on, so two overlapping checks never alert twice.
  mutating func claim(_ items: [LiveNotification], now: Int64) -> [LiveNotification] {
    let seen = Set(known)
    let oldest = min(checkedAt, now) - Self.lateArrival
    let fresh = items
      .filter { !$0.read && !seen.contains($0.id) && $0.createdAt >= oldest }
      .sorted { $0.createdAt < $1.createdAt }
    let listed = items.map(\.id)
    let current = Set(listed)
    known = Array((listed + known.filter { !current.contains($0) }).prefix(Self.capacity))
    checkedAt = now
    return Array(fresh.suffix(Self.perCheck))
  }

  mutating func release(_ ids: [String]) {
    known.removeAll { ids.contains($0) }
  }
}
