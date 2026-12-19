import SwiftUI

struct LiveAccountPluginsView: View {
  @ObservedObject var model: LiveAccountPluginsModel
  @State private var turningOn: LiveAccountPlugin?
  @State private var turningOff: LiveAccountPlugin?

  var body: some View {
    List {
      LiveSection {
        Text("The admin of this server added these plugins. A plugin you turn on hears what you play and can act for you with what you give it. Turning it off deletes what you gave it.")
          .font(.subheadline)
          .foregroundStyle(.secondary)
        if let error = model.error {
          Label { Text(verbatim: error) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange) }
        }
      }
      if model.isLoaded, model.plugins.isEmpty {
        LiveSection { Text("No plugin on this server works with accounts.").foregroundStyle(.secondary) }
      }
      ForEach(model.plugins) { plugin in
        LiveSection {
          header(plugin)
          if plugin.enabled {
            ForEach(plugin.fields) { field in
              LiveAccountPluginFieldRow(plugin: plugin, field: field, model: model)
            }
          }
        }
      }
    }
    .liveGroupedList()
    .navigationTitle("Plugins")
    .navigationBarTitleDisplayMode(.inline)
    .task { await model.load() }
    .refreshable { await model.load() }
    .sheet(item: $turningOn) { plugin in
      LiveAccountPluginWarning(plugin: plugin) { Task { await model.turnOn(plugin) } }
    }
    .alert(
      Text("Turn off \(turningOff?.name ?? "")?"),
      isPresented: Binding(get: { turningOff != nil }, set: { if !$0 { turningOff = nil } }),
      presenting: turningOff
    ) { plugin in
      Button("Turn off", role: .destructive) { Task { await model.turnOff(plugin) } }
      Button("Cancel", role: .cancel) {}
    } message: { _ in
      Text("It stops hearing what you play, and everything you gave it is deleted.")
    }
    .accessibilityIdentifier("live.settings.plugins")
  }

  private func header(_ plugin: LiveAccountPlugin) -> some View {
    Toggle(isOn: Binding(
      get: { plugin.enabled },
      set: { if $0 { turningOn = plugin } else { turningOff = plugin } }
    )) {
      HStack(spacing: 12) {
        icon(plugin)
          .frame(width: 36, height: 36)
          .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
          .accessibilityHidden(true)
        VStack(alignment: .leading, spacing: 2) {
          Text(verbatim: plugin.name)
          if !plugin.description.isEmpty {
            Text(verbatim: plugin.description).font(.footnote).foregroundStyle(.secondary)
          }
        }
      }
    }
    .disabled(model.isSaving)
    .accessibilityLabel(Text("Use \(plugin.name) with my account"))
    .accessibilityHint(Text(verbatim: plugin.description))
  }

  @ViewBuilder
  private func icon(_ plugin: LiveAccountPlugin) -> some View {
    if let icon = plugin.icon, !icon.isEmpty {
      LiveRemoteImage(url: LiveImageURLResolver.resolve(icon), contentMode: .fit)
    } else {
      Image(systemName: "puzzlepiece.extension.fill").foregroundStyle(.secondary)
    }
  }
}
