import Foundation

// Live alerts exist only with a linked Twitch account on a server that keeps them: `alerts` stays nil otherwise and
// every control built on it hides.
@MainActor
final class LiveTwitchLiveAlertsModel: ObservableObject {
  @Published private(set) var alerts: LiveTwitchLiveAlerts?
  @Published private(set) var failed = false

  func load(_ account: LiveTwitchAccountServiceProtocol) async {
    guard let status = try? await account.account(), status.linked else {
      alerts = nil
      return
    }
    alerts = try? await account.liveAlerts()
  }

  func setEnabled(_ enabled: Bool, account: LiveTwitchAccountServiceProtocol) async {
    guard let before = alerts else { return }
    alerts?.enabled = enabled
    do {
      try await account.setLiveAlerts(enabled: enabled)
      failed = false
    } catch {
      alerts = before
      failed = true
    }
  }

  func set(_ login: String, notifies: Bool, account: LiveTwitchAccountServiceProtocol) async {
    guard let before = alerts else { return }
    let key = login.lowercased()
    alerts?.mutedChannels.removeAll { $0 == key }
    if !notifies { alerts?.mutedChannels.append(key) }
    do {
      try await account.setLiveAlerts(login: key, enabled: notifies)
      failed = false
    } catch {
      alerts = before
      failed = true
    }
  }
}
