import SwiftUI

struct TVPlaylistPicker: View {
  let actions: LiveVideoQuickActionsViewModel
  let onClose: () -> Void

  var body: some View {
    HStack {
      Spacer()
      VStack(alignment: .leading, spacing: 24) {
        Text("Save to playlist").font(TVType.headline).foregroundStyle(TVPalette.textHigh)
        ScrollView(.vertical) {
          VStack(alignment: .leading, spacing: 14) { TVPlaylistPickerRows(actions: actions) }
            .padding(.vertical, 12)
        }
        .scrollClipDisabled()
        .frame(maxHeight: 640)
      }
      .padding(48)
      .frame(width: 720)
      .fixedSize(horizontal: false, vertical: true)
      .tvGlassPanel(cornerRadius: 44)
      .frame(maxHeight: .infinity, alignment: .top)
      .padding(.vertical, 40)
      .padding(.trailing, 64)
    }
    .ignoresSafeArea(edges: [.horizontal, .bottom])
    .focusSection()
    .onExitCommand(perform: onClose)
  }
}

struct TVPlaylistPickerRows: View {
  @StateObject private var model: LivePlaylistPickerModel
  @State private var creates = false
  @State private var name = ""
  @FocusState private var newFocused: Bool

  init(actions: LiveVideoQuickActionsViewModel) {
    _model = StateObject(wrappedValue: LivePlaylistPickerModel(video: actions.video, service: actions.playlistsService))
  }

  var body: some View {
    Group {
      Button { creates = true } label: {
        Label("New playlist", systemImage: "plus").frame(width: 560, alignment: .leading)
      }
      .buttonStyle(.tvPill)
      .focused($newFocused)
      if let message = model.errorMessage {
        Text(verbatim: message).font(TVType.meta).foregroundStyle(TVPalette.accent).frame(width: 560, alignment: .leading)
      }
      switch model.state {
      case .loading:
        ProgressView().frame(width: 560).padding(.top, 24)
      case let .failed(message):
        Text(verbatim: message).font(TVType.body).foregroundStyle(TVPalette.textMid).frame(width: 560, alignment: .leading)
        Button("Try again") { Task { await model.load() } }.buttonStyle(.tvPill)
      case .loaded:
        if model.playlists.isEmpty {
          Text("You have no playlist yet.").font(TVType.body).foregroundStyle(TVPalette.textMid)
        }
        ForEach(model.playlists) { row($0) }
      }
    }
    .onAppear { Task { newFocused = true } }
    .task { await model.load() }
    .alert("New playlist", isPresented: $creates) {
      TextField("Name", text: $name)
      Button("Create") {
        let chosen = name
        name = ""
        Task { await model.create(name: chosen) }
      }
      Button("Cancel", role: .cancel) { name = "" }
    } message: {
      Text("The video is added to it right away.")
    }
  }

  private func row(_ playlist: LivePlaylist) -> some View {
    let held = model.holds(playlist)
    return Button {
      model.errorMessage = nil
      Task { await model.toggle(playlist) }
    } label: {
      HStack(spacing: 20) {
        Text(verbatim: playlist.name).lineLimit(1)
        Spacer()
        if held == nil || model.changing.contains(playlist.id) {
          ProgressView()
        } else if held == true {
          Image(systemName: "checkmark")
        }
      }
      .frame(width: 560, alignment: .leading)
    }
    .buttonStyle(.tvPill)
    .accessibilityAddTraits(held == true ? .isSelected : [])
    .accessibilityHint(held == true ? Text("Removes the video from this playlist.") : Text("Adds the video to this playlist."))
  }
}

extension View {
  func tvGlassPanel(cornerRadius: CGFloat) -> some View {
    let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    return background(TVPalette.surface.opacity(0.72), in: shape)
      .background(.ultraThinMaterial, in: shape)
      .overlay(shape.strokeBorder(TVPalette.textHigh.opacity(0.12), lineWidth: 1.5))
      .shadow(color: .black.opacity(0.45), radius: 40, y: 16)
  }
}
