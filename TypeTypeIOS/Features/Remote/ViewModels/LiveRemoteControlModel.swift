import Foundation

@MainActor
final class LiveRemoteControlModel: ObservableObject {
  @Published private(set) var state: LiveRemoteState
  @Published private(set) var problem: LiveRemoteFailure?
  @Published private(set) var presses = 0
  private var receivedAt = Date()
  private let service: LiveRemoteServiceProtocol
  private let streams: LiveRemoteStreams

  init(device: LiveRemoteState, service: LiveRemoteServiceProtocol, streams: LiveRemoteStreams) {
    state = device
    self.service = service
    self.streams = streams
  }

  // An Apple TV takes no arrow outside its player: tvOS lets no app move the focus of the screen.
  var isAppleTV: Bool { state.deviceID.hasPrefix("appletv-") }

  var takesArrows: Bool { !isAppleTV || state.screen == .player }

  func follow() async {
    for await event in streams.watch(deviceID: state.deviceID) {
      switch event {
      case let .state(next):
        state = next
        receivedAt = Date()
        if problem == .offline { problem = nil }
      case .gone:
        problem = .offline
      }
    }
  }

  func send(_ command: LiveRemoteCommand) {
    presses += 1
    let deviceID = state.deviceID
    Task {
      do {
        try await service.send(command, to: deviceID)
        if problem == .tooFast { problem = nil }
      } catch let failure as LiveRemoteFailure {
        problem = failure
      } catch {
        problem = .refused
      }
    }
  }

  func dismissProblem() {
    problem = nil
  }

  // Between two states the TV is still playing: the bar moves on its own instead of jumping every two seconds.
  func position(at date: Date) -> TimeInterval {
    let base = TimeInterval(state.positionMs) / 1_000
    guard state.playing else { return base }
    let elapsed = max(0, date.timeIntervalSince(receivedAt))
    return min(base + elapsed, max(TimeInterval(state.durationMs) / 1_000, base))
  }
}
