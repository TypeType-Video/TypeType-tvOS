import Foundation

// The TVs of the account, refreshed while the app is in front. A server without the remote hub answers 404 once and
// the remote stays hidden for the session.
@MainActor
final class LiveRemoteDevicesModel: ObservableObject {
  static let refreshInterval: Duration = .seconds(20)

  @Published private(set) var devices: [LiveRemoteState] = []
  @Published private(set) var supported = true
  private(set) var service: LiveRemoteServiceProtocol?
  private(set) var streams: LiveRemoteStreams?
  private var scope: String?

  // The instance or the account can change under the same view: each run starts from the current dependencies. The
  // list is only emptied for another scope: returning to the app must not hide the TV button under a finger.
  func run(scope: String, service: LiveRemoteServiceProtocol?, streams: LiveRemoteStreams?) async {
    self.service = service
    self.streams = streams
    supported = service != nil && streams != nil
    if scope != self.scope || !supported {
      self.scope = scope
      devices = []
    }
    await run()
  }

  private func run() async {
    while !Task.isCancelled, supported {
      await refresh()
      try? await Task.sleep(for: Self.refreshInterval)
    }
  }

  func refresh() async {
    guard let service, supported else { return }
    do {
      let listed = try await service.devices()
      if listed != devices { devices = listed }
    } catch LiveRemoteFailure.unsupported {
      supported = false
      devices = []
    } catch {
      AppLogger.network.failure("Listing the TVs of the account", error)
    }
  }

  func play(_ video: LiveVideoItem, on device: LiveRemoteState) async -> Bool {
    guard let service, URL(string: video.url)?.scheme?.hasPrefix("http") == true else { return false }
    do {
      try await service.send(.open(url: video.url), to: device.deviceID)
      return true
    } catch {
      AppLogger.network.failure("Sending a video to the TV", error)
      await refresh()
      return false
    }
  }
}
