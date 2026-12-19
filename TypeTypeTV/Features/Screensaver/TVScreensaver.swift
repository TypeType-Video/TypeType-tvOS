import SwiftUI

enum TVScreensaver {
  static let minutesKey = "tv.screensaver.minutes"
  static let styleKey = "tv.screensaver.style"
  static let dimKey = "tv.screensaver.dim"
  static let minutes = [0, 2, 5, 10, 15, 30]
  static let dims = [0, 25, 50, 75, 100]

  static var defaultMinutes: Int {
    UserDefaults.standard.object(forKey: "tv.screensaver.clock") as? Bool == false ? 0 : 5
  }
}

enum TVScreensaverStyle: String, CaseIterable {
  case clock
  case mascots
  case thumbnails
  case logo

  var title: String {
    switch self {
    case .clock: String(localized: "Clock")
    case .mascots: String(localized: "Tyme and Piko")
    case .thumbnails: String(localized: "Thumbnails")
    case .logo: String(localized: "Logo")
    }
  }
}

private struct TVStartScreensaverKey: EnvironmentKey {
  static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
  var tvStartScreensaver: () -> Void {
    get { self[TVStartScreensaverKey.self] }
    set { self[TVStartScreensaverKey.self] = newValue }
  }
}

struct TVScreensaverHost: ViewModifier {
  let allowed: Bool
  @Binding var showing: Bool
  let homeFeed: HomeFeedServiceProtocol
  @AppStorage(TVScreensaver.minutesKey) private var minutes = TVScreensaver.defaultMinutes
  @StateObject private var idle = TVIdleWatch()

  func body(content: Content) -> some View {
    content
      .environment(\.tvStartScreensaver) { showing = true }
      .fullScreenCover(isPresented: $showing) {
        TVScreensaverScreen(loadArt: { await Self.art(from: homeFeed) }, onWake: { showing = false })
      }
      .task(id: allowed ? minutes : 0) {
        idle.install()
        idle.touch()
        guard allowed, minutes > 0 else { return }
        while (try? await Task.sleep(for: .seconds(10))) != nil {
          if !showing, idle.idleTime >= .seconds(minutes * 60) {
            TVJournal.note("screensaver", "shown")
            showing = true
          }
        }
      }
      .onChange(of: showing) { _, shown in if !shown { idle.touch() } }
  }

  private static func art(from service: HomeFeedServiceProtocol) async -> [LiveVideoItem] {
    do {
      let page = try await service.recommendations(serviceID: 0, intent: "auto", limit: 20, cursor: nil)
      return page.suggestions.filter { !$0.isLive && !$0.isShortForm && !$0.thumbnailURL.isEmpty }
    } catch {
      AppLogger.network.failure("Loading the screensaver pictures", error)
      return []
    }
  }
}
