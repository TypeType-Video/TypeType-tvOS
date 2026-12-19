import SwiftUI

struct LivePlaylistPickerSheet: View {
  @StateObject private var model: LivePlaylistPickerModel
  @State private var creates = false
  @State private var name = ""
  @Environment(\.dismiss) private var dismiss

  init(video: LiveVideoItem, service: LivePlaylistsServiceProtocol) {
    _model = StateObject(wrappedValue: LivePlaylistPickerModel(video: video, service: service))
  }

  var body: some View {
    NavigationStack {
      List {
        Section {
          Button { creates = true } label: {
            Label("New playlist", systemImage: "plus")
          }
          .disabled(model.isCreating || model.state != .loaded)
          .accessibilityIdentifier("live.playlist-picker.new")
        }
        Section { playlists }
      }
      .navigationTitle("Save to playlist")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
      }
    }
    .presentationDetents([.medium, .large])
    .task { await model.load() }
    .sensoryFeedback(.selection, trigger: model.changing) { old, new in old.isEmpty && !new.isEmpty }
    .alert("New playlist", isPresented: $creates) {
      TextField("Name", text: $name)
        .textInputAutocapitalization(.sentences)
      Button("Cancel", role: .cancel) { name = "" }
      Button("Create") {
        let chosen = name
        name = ""
        Task { await model.create(name: chosen) }
      }
      .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    } message: {
      Text("The video is added to it right away.")
    }
    .alert("Library", isPresented: errorBinding) {
      Button("OK") { model.errorMessage = nil }
    } message: {
      Text(model.errorMessage ?? "")
    }
  }

  @ViewBuilder
  private var playlists: some View {
    switch model.state {
    case .loading:
      ProgressView().frame(maxWidth: .infinity)
    case let .failed(message):
      VStack(alignment: .leading, spacing: 8) {
        Text(message).foregroundStyle(.secondary)
        Button("Try again") { Task { await model.load() } }
      }
    case .loaded:
      if model.playlists.isEmpty {
        Text("No custom playlists").foregroundStyle(.secondary)
      }
      ForEach(model.playlists) { row($0) }
    }
  }

  private func row(_ playlist: LivePlaylist) -> some View {
    let held = model.holds(playlist)
    return Button {
      Task { await model.toggle(playlist) }
    } label: {
      HStack {
        VStack(alignment: .leading, spacing: 2) {
          Text(verbatim: playlist.name).foregroundStyle(.primary)
          Text("\(playlist.videoCount) videos").font(.caption).foregroundStyle(.secondary)
        }
        Spacer()
        if held == nil || model.changing.contains(playlist.id) {
          ProgressView()
        } else if held == true {
          Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(.tint)
        }
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .disabled(held == nil || model.changing.contains(playlist.id))
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(held == true ? [.isButton, .isSelected] : .isButton)
    .accessibilityHint(held == true ? Text("Removes the video from this playlist.") : Text("Adds the video to this playlist."))
    .accessibilityIdentifier("live.playlist-picker.row")
  }

  private var errorBinding: Binding<Bool> {
    Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })
  }
}
