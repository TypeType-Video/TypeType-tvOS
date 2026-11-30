import SwiftUI

private struct LiveRemoteDevicesKey: EnvironmentKey {
  static let defaultValue: LiveRemoteDevicesModel? = nil
}

extension EnvironmentValues {
  var liveRemoteDevices: LiveRemoteDevicesModel? {
    get { self[LiveRemoteDevicesKey.self] }
    set { self[LiveRemoteDevicesKey.self] = newValue }
  }
}

struct LiveRemoteSheet: View {
  @ObservedObject var model: LiveRemoteDevicesModel
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      Group {
        if model.devices.count == 1, let device = model.devices.first {
          controller(device)
        } else {
          list
        }
      }
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
      }
    }
    .presentationDetents([.large])
    .presentationDragIndicator(.visible)
  }

  @ViewBuilder
  private func controller(_ device: LiveRemoteState) -> some View {
    if let service = model.service, let streams = model.streams {
      LiveRemoteControllerView(device: device, service: service, streams: streams)
        .id(device.deviceID)
    }
  }

  private var list: some View {
    List {
      LiveSection {
        ForEach(model.devices) { device in
          NavigationLink { controller(device) } label: {
            Label {
              VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: device.name)
                Group {
                  if let video = device.video, device.screen == .player {
                    Text(verbatim: video.title)
                  } else {
                    Text(LiveRemoteControllerView.screenTitle(device.screen))
                  }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
              }
            } icon: {
              Image(systemName: device.deviceID.hasPrefix("appletv-") ? "appletv" : "tv")
            }
          }
        }
      } footer: {
        Text("TVs with TypeType open and signed in to this account.")
      }
    }
    .liveGroupedList()
    .overlay {
      if model.devices.isEmpty {
        ContentUnavailableView {
          Label("No TV online", systemImage: "tv.slash")
        } description: {
          Text("Open TypeType on a TV signed in to this account, then come back here.")
        } actions: {
          Button("Refresh") { Task { await model.refresh() } }
        }
      }
    }
    .refreshable { await model.refresh() }
    .navigationTitle("TV remote")
    .navigationBarTitleDisplayMode(.inline)
  }
}

// "Play on TV": one entry for one TV, a submenu to pick among several, nothing without a TV online. The phone pauses
// once the TV has the video, as on Android.
struct LivePlayOnTVMenu: View {
  let video: LiveVideoItem
  var iconOnly = false
  var onSent: () -> Void = {}
  @Environment(\.liveRemoteDevices) private var devices

  var body: some View {
    if let devices, video.url.hasPrefix("http") {
      LivePlayOnTVMenuContent(model: devices, video: video, iconOnly: iconOnly, onSent: onSent)
    }
  }
}

private struct LivePlayOnTVMenuContent: View {
  @ObservedObject var model: LiveRemoteDevicesModel
  let video: LiveVideoItem
  let iconOnly: Bool
  let onSent: () -> Void

  var body: some View {
    if !model.devices.isEmpty {
      if model.devices.count == 1, !iconOnly, let device = model.devices.first {
        Button { send(to: device) } label: {
          Label { Text("Play on \(device.name)") } icon: { Image(systemName: "tv") }
        }
      } else {
        Menu {
          ForEach(model.devices) { device in
            Button { send(to: device) } label: { Text(verbatim: device.name) }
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
        .accessibilityLabel(Text("Play on TV"))
        .accessibilityIdentifier("live.remote.play-on-tv")
      }
    }
  }

  private func send(to device: LiveRemoteState) {
    Task {
      if await model.play(video, on: device) { onSent() }
    }
  }
}
