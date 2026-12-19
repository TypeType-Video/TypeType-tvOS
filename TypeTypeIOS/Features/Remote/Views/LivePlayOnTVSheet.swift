import SwiftUI

struct LivePlayOnTVButton: View {
  let video: LiveVideoItem
  let action: () -> Void
  @Environment(\.liveRemoteDevices) private var devices

  var body: some View {
    if let devices, video.url.hasPrefix("http") {
      LivePlayOnTVButtonContent(model: devices, action: action)
    }
  }
}

private struct LivePlayOnTVButtonContent: View {
  @ObservedObject var model: LiveRemoteDevicesModel
  let action: () -> Void

  var body: some View {
    if !model.devices.isEmpty {
      Button("Play on TV", systemImage: "tv", action: action)
        .accessibilityIdentifier("live.remote.play-on-tv")
    }
  }
}

struct LivePlayOnTVSheet: View {
  let video: LiveVideoItem
  let toasts: LiveToastCenter
  let onPlayed: () -> Void
  @Environment(\.liveRemoteDevices) private var devices
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      List {
        if let devices {
          ForEach(devices.devices) { device in
            LiveSection {
              LivePlayOnTVChoices(
                model: devices, device: device, video: video, toasts: toasts, onChosen: { dismiss() }, onPlayed: onPlayed
              )
              .foregroundStyle(.primary)
            } header: {
              Text(verbatim: device.name).liveSectionHeader()
            }
          }
        }
      }
      .liveGroupedList()
      .navigationTitle("Play on TV")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
      }
    }
    .presentationDetents([.medium, .large])
  }
}
