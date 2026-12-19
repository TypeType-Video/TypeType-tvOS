import Foundation

// One answer for the prewarm and the player: a different quality on each side opens a second session on the server.
@MainActor
final class LiveStartQuality {
  static let mobileChoices = ["144p", "240p", "360p", "480p", "720p", "1080p", "1440p", "2160p"]

  private let preferences: LiveAppPreferencesStore
  private let connectivity: LiveConnectivityMonitor

  init(preferences: LiveAppPreferencesStore, connectivity: LiveConnectivityMonitor) {
    self.preferences = preferences
    self.connectivity = connectivity
  }

  func quality(for accountQuality: String) -> String {
    #if os(tvOS)
    return accountQuality
    #else
    guard connectivity.isMetered else { return accountQuality }
    return Self.limited(accountQuality, to: preferences.preferences.playerMobileDataQuality)
    #endif
  }

  nonisolated static func limited(_ quality: String, to mobile: String) -> String {
    guard let limit = height(mobile) else { return quality }
    return limit < height(quality) ?? 1_080 ? mobile : quality
  }

  private nonisolated static func height(_ quality: String) -> Int? {
    Int(quality.prefix { $0.isNumber })
  }
}
