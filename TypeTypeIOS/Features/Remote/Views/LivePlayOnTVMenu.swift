import SwiftUI

// Nothing without a TV online. The phone pauses once the TV plays the video.
struct LivePlayOnTVMenu: View {
  let video: LiveVideoItem
  let toasts: LiveToastCenter
  var iconOnly = false
  var onPlayed: () -> Void = {}
  @Environment(\.liveRemoteDevices) private var devices

  var body: some View {
    if let devices, video.url.hasPrefix("http") {
      LivePlayOnTVMenuContent(model: devices, video: video, toasts: toasts, iconOnly: iconOnly, onPlayed: onPlayed)
    }
  }
}

private struct LivePlayOnTVMenuContent: View {
  @ObservedObject var model: LiveRemoteDevicesModel
  let video: LiveVideoItem
  let toasts: LiveToastCenter
  let iconOnly: Bool
  let onPlayed: () -> Void

  var body: some View {
    if !model.devices.isEmpty {
      Menu {
        ForEach(model.devices) { device in
          Section {
            LivePlayOnTVChoices(model: model, device: device, video: video, toasts: toasts, onPlayed: onPlayed)
          } header: {
            Text(verbatim: device.name)
          }
        }
      } label: {
        if iconOnly {
          Image(systemName: "tv")
            .font(.title3)
            .frame(width: 44, height: 44)
            .background(Color.secondary.opacity(0.16), in: Circle())
        } else {
          Label("Play on TV", systemImage: "tv")
        }
      }
      .buttonStyle(.plain)
      .accessibilityLabel(Text("Play on TV"))
      .accessibilityIdentifier("live.remote.play-on-tv")
    }
  }
}

struct LivePlayOnTVChoices: View {
  let model: LiveRemoteDevicesModel
  let device: LiveRemoteState
  let video: LiveVideoItem
  let toasts: LiveToastCenter
  var onChosen: () -> Void = {}
  var onPlayed: () -> Void = {}

  var body: some View {
    Button("Play now", systemImage: "play.fill") { send(.play) }
    Button("Play next", systemImage: "text.insert") { send(.playNext) }
    Button("Add to queue", systemImage: "text.badge.plus") { send(.queue) }
  }

  private func send(_ delivery: LiveTVDelivery) {
    onChosen()
    Task {
      switch await model.send(video, as: delivery, to: device) {
      case .success:
        toasts.show(message(for: delivery), detail: device.name)
        if delivery == .play { onPlayed() }
      case .failure(.offline):
        toasts.show(String(localized: "This TV is no longer online."), detail: device.name, tone: .failure)
      case .failure:
        toasts.show(String(localized: "The TV did not take the video."), detail: device.name, tone: .failure)
      }
    }
  }

  private func message(for delivery: LiveTVDelivery) -> String {
    switch delivery {
    case .play: String(localized: "Playing on the TV")
    case .playNext: String(localized: "Playing next on the TV")
    case .queue: String(localized: "Added to the TV queue")
    }
  }
}
