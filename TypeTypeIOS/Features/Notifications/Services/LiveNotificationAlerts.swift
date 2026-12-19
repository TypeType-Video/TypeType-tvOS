import Foundation

// The server sends no Apple push: each check turns the account's new unread notifications into local alerts, while the
// app is open and whenever iOS wakes it in the background.
@MainActor
final class LiveNotificationAlerts {
  private let service: LiveNotificationsServiceProtocol
  private let poster: LiveNotificationPosting
  private let defaults: UserDefaults
  private let scope: () -> String?
  private let now: () -> Date

  init(
    service: LiveNotificationsServiceProtocol,
    poster: LiveNotificationPosting,
    defaults: UserDefaults = .standard,
    scope: @escaping () -> String?,
    now: @escaping () -> Date = Date.init
  ) {
    self.service = service
    self.poster = poster
    self.defaults = defaults
    self.scope = scope
    self.now = now
  }

  var isAvailable: Bool { scope() != nil }

  var needsBaseline: Bool {
    guard let scope = scope() else { return false }
    return ledger(for: scope) == nil
  }

  // Returns the unread count the list came with, nil when nothing could be read for this account.
  func check(inForeground: Bool) async -> Int? {
    guard let account = scope() else { return nil }
    let page: LiveNotificationsPage
    do {
      page = try await service.notifications(page: 0, limit: 20)
    } catch is CancellationError {
      return nil
    } catch {
      AppLogger.app.failure("Reading new notifications", error)
      return nil
    }
    let permission = await poster.permission()
    guard !Task.isCancelled, scope() == account else { return nil }
    // A server still building its list answers with an empty page: a baseline taken from it would alert everything.
    guard page.available else { return page.unreadCount }
    let time = Int64(now().timeIntervalSince1970 * 1_000)
    guard var ledger = ledger(for: account) else {
      save(LiveAlertLedger(baseline: page.items, now: time), for: account)
      return page.unreadCount
    }
    guard permission != .notDetermined else { return page.unreadCount }
    let fresh = ledger.claim(page.items, now: time)
    save(ledger, for: account)
    if permission.allowsAlerts {
      await post(fresh, inForeground: inForeground, account: account)
    }
    return page.unreadCount
  }

  func showBadge(_ count: Int) async {
    guard await poster.permission().allowsAlerts else { return }
    do {
      try await poster.setBadge(count)
    } catch {
      AppLogger.app.failure("Updating the app badge", error)
    }
  }

  // With the app open only the newest one interrupts; the others go straight to Notification Center.
  private func post(_ items: [LiveNotification], inForeground: Bool, account: String) async {
    for item in items {
      do {
        try await poster.post(item, quietly: inForeground && item.id != items.last?.id)
      } catch {
        AppLogger.app.failure("Posting a notification", error)
        guard var ledger = ledger(for: account) else { continue }
        ledger.release([item.id])
        save(ledger, for: account)
      }
    }
  }

  private func key(_ account: String) -> String { "live.notifications.alerts.\(account)" }

  private func ledger(for account: String) -> LiveAlertLedger? {
    defaults.data(forKey: key(account)).flatMap { try? JSONDecoder().decode(LiveAlertLedger.self, from: $0) }
  }

  private func save(_ ledger: LiveAlertLedger, for account: String) {
    do {
      defaults.set(try JSONEncoder().encode(ledger), forKey: key(account))
    } catch {
      AppLogger.app.failure("Saving the alerted notifications", error)
    }
  }
}
