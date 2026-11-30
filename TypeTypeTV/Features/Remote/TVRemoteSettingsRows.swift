import SwiftUI

struct TVRemoteSettingsRows: View {
  @Environment(\.tvRemote) private var remote

  var body: some View {
    if let remote { TVRemoteSettingsContent(remote: remote) }
  }
}

private struct TVRemoteSettingsContent: View {
  @ObservedObject var remote: TVRemoteReceiver
  @State private var renaming = false
  @State private var draft = ""

  var body: some View {
    TVSettingRow(systemImage: "tv", title: "TV name", summary: "The name your phone shows for this Apple TV.",
                 trailing: .value(remote.name)) {
      draft = remote.name
      renaming = true
    }
    .alert("TV name", isPresented: $renaming) {
      TextField("TV name", text: $draft)
      Button("Save") { remote.rename(draft) }
      Button("Cancel", role: .cancel) {}
    }
    TVSettingRow(systemImage: "dot.radiowaves.left.and.right", title: "Phone remote", summary: statusSummary,
                 trailing: .value(statusTitle))
    TVSettingRow(systemImage: "iphone", title: "How to use it",
                 summary: "On an iPhone or an Android phone signed in to this account, open TypeType and press the TV button at the top of Home. The phone can then search, open a video, play, pause, seek and change the volume here.")
  }

  private var statusTitle: String {
    switch remote.status {
    case .connected: String(localized: "Ready")
    case .connecting, nil: String(localized: "Connecting")
    case .unsupported: String(localized: "Not available")
    case .refused: String(localized: "Too many TVs")
    }
  }

  private var statusSummary: LocalizedStringKey {
    switch remote.status {
    case .connected: "A phone signed in to this account can control this Apple TV."
    case .connecting, nil: "Waiting for the instance."
    case .unsupported: "This instance has no phone remote. It needs the Go server of TypeType 1.21 or newer."
    case .refused: "This account already has eight TVs connected. This one tries again in a minute."
    }
  }
}
