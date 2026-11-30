import SwiftUI

// Shown once a TV of the account is online: the remote has nothing to do before that.
struct LiveRemoteToolbarButton: View {
  @Environment(\.liveRemoteDevices) private var devices

  var body: some View {
    if let devices { LiveRemoteToolbarContent(model: devices) }
  }
}

private struct LiveRemoteToolbarContent: View {
  @ObservedObject var model: LiveRemoteDevicesModel
  @State private var presents = false

  var body: some View {
    if !model.devices.isEmpty {
      Button { presents = true } label: { Image(systemName: "tv") }
        .accessibilityLabel(Text("TV remote"))
        .accessibilityIdentifier("live.home.remote")
        .sheet(isPresented: $presents) { LiveRemoteSheet(model: model) }
    }
  }
}
