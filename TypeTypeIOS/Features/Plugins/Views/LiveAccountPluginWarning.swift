import SwiftUI

struct LiveAccountPluginWarning: View {
  let plugin: LiveAccountPlugin
  let onConfirm: () -> Void
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      List {
        LiveSection {
          point("ear", "It hears what you play on every device: the title, the channel, the position, and when you pause or stop.")
          point("person.badge.key", "It acts on another site with what you give it. That site may refuse it, or limit or close your account there.")
          if plugin.hasSecrets {
            point("lock", "What you type in its secret fields is stored encrypted, never shown again, and only given to this plugin.")
          }
          if !plugin.isOfficial {
            point("exclamationmark.triangle", "TypeType does not review community plugins. Turn it on only if you trust its author.")
          }
        }
        LiveSection {
          if plugin.hosts.isEmpty {
            Text("No host").foregroundStyle(.secondary)
          }
          ForEach(plugin.hosts, id: \.self) { host in
            Text(verbatim: host).font(.callout.monospaced()).textSelection(.enabled)
          }
        } header: {
          Text("It can reach these sites for you").liveSectionHeader()
        }
      }
      .liveGroupedList()
      .navigationTitle(Text("Turn on \(plugin.name)?"))
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        ToolbarItem(placement: .confirmationAction) {
          Button("Turn on") {
            dismiss()
            onConfirm()
          }
          .accessibilityIdentifier("live.settings.plugins.confirm")
        }
      }
    }
    .presentationDetents([.medium, .large])
  }

  private func point(_ systemImage: String, _ text: LocalizedStringKey) -> some View {
    Label { Text(text).font(.subheadline) } icon: { Image(systemName: systemImage).foregroundStyle(.secondary) }
  }
}
