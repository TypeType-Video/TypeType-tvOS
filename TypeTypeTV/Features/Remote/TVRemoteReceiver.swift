import SwiftUI

@MainActor
final class TVRemoteReceiver: ObservableObject {
  static let deviceKey = "tv.remote.device-id"
  static let nameKey = "tv.remote.name"
  static let nameLimit = 40
  static let volumeSteps = 10

  @Published private(set) var status: LiveRemoteLinkStatus?
  @Published private(set) var name: String
  @Published private(set) var volumeStep = TVRemoteReceiver.volumeSteps
  @Published private(set) var volumeChanges = 0
  @Published private(set) var announcement: TVRemoteAnnouncement?
  let deviceID: String
  var screen = LiveRemoteScreen.home
  weak var player: TVPlayerSession?
  weak var controller: LivePlayerController?
  private let defaults: UserDefaults
  private var announcementEnd: Task<Void, Never>?

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    if let stored = defaults.string(forKey: Self.deviceKey), !stored.isEmpty {
      deviceID = stored
    } else {
      deviceID = "appletv-" + UUID().uuidString.lowercased()
      defaults.set(deviceID, forKey: Self.deviceKey)
    }
    name = Self.clean(defaults.string(forKey: Self.nameKey) ?? "").nonEmpty ?? "Apple TV"
  }

  func rename(_ value: String) {
    guard let clean = Self.clean(value).nonEmpty else { return }
    name = clean
    defaults.set(clean, forKey: Self.nameKey)
  }

  func run(dependencies: AppDependencies, handle: @escaping @MainActor (LiveRemoteCommand) -> Void) async {
    guard let streams = dependencies.remoteStreams, let service = dependencies.remoteService else { return }
    status = nil
    let publisher = Task { await publish(service) }
    defer { publisher.cancel() }
    let deviceID = deviceID
    for await event in streams.commands(deviceID: deviceID, name: { await MainActor.run { self.name } }) {
      switch event {
      case let .status(status):
        self.status = status
        TVJournal.note("remote", "status \(status)")
      case let .command(command):
        TVJournal.note("remote", "command \(command)")
        handle(command)
      }
    }
  }

  func attach(_ session: TVPlayerSession, controller: LivePlayerController) {
    player = session
    self.controller = controller
    controller.player.volume = gain
    applyVolume(to: controller.nativePlayback)
  }

  func detach(_ session: TVPlayerSession) {
    guard player === session else { return }
    player = nil
    controller = nil
  }

  func announce(_ label: String, title: String) {
    announcement = TVRemoteAnnouncement(label: label, title: title)
    AccessibilityNotification.Announcement("\(label). \(title)").post()
    announcementEnd?.cancel()
    announcementEnd = Task {
      guard (try? await Task.sleep(for: .seconds(3))) != nil else { return }
      announcement = nil
    }
  }

  func changeVolume(by steps: Int) {
    guard let controller else { return }
    volumeStep = min(max(volumeStep + steps, 0), Self.volumeSteps)
    volumeChanges += 1
    controller.player.volume = gain
    controller.nativePlayback?.player.volume = gain
  }

  func applyVolume(to native: LiveNativePlayback?) {
    native?.player.volume = gain
  }

  private var gain: Float {
    volumeStep == 0 ? 0 : Float(pow(10, Double(volumeStep - Self.volumeSteps) * 3 / 20))
  }

  func toggleMute() {
    guard let controller else { return }
    controller.setMuted(!controller.muted)
  }

  var state: LiveRemoteState {
    var state = LiveRemoteState(deviceID: deviceID, name: name, screen: controller == nil ? screen : .player)
    if let controller {
      let video = controller.video.resolving(with: controller.stream)
      state.video = LiveRemoteVideo(url: video.url, title: video.title, channel: video.uploaderName, thumbnail: video.thumbnailURL)
      state.positionMs = Int64((controller.position * 1_000).rounded())
      state.durationMs = Int64((max(controller.duration, 0) * 1_000).rounded())
      state.playing = controller.state == .playing
    }
    return state
  }

  private func publish(_ service: LiveRemoteServiceProtocol) async {
    var last: LiveRemoteState?
    var sentAt = ContinuousClock.now
    while !Task.isCancelled {
      try? await Task.sleep(for: .milliseconds(500))
      guard status == .connected else {
        last = nil
        continue
      }
      let current = state
      let elapsed = ContinuousClock.now - sentAt
      let expected = (last?.positionMs ?? 0) + ((last?.playing ?? false) ? elapsed.milliseconds : 0)
      let jumped = abs(current.positionMs - expected) > 1_500
      var settled = current
      settled.positionMs = last?.positionMs ?? 0
      let changed = last == nil || jumped || settled != last
      let due = elapsed >= (current.playing ? .seconds(2) : .seconds(5))
      guard changed || due else { continue }
      last = current
      sentAt = .now
      try? await service.publish(current)
    }
  }

  private static func clean(_ value: String) -> String {
    String(value.split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(nameLimit))
  }
}

private extension String {
  var nonEmpty: String? { isEmpty ? nil : self }
}

private extension Duration {
  var milliseconds: Int64 { components.seconds * 1_000 + components.attoseconds / 1_000_000_000_000_000 }
}
