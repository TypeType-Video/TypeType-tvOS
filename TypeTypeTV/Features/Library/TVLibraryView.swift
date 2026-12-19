import SwiftUI

enum TVLibrarySection: Hashable {
  case history
  case favorites
  case watchLater
  case playlist(LivePlaylist)
  case saved(LiveSavedPlaylist)
}

struct TVLibraryView: View {
  @StateObject private var collections: LivePlaylistsViewModel
  @StateObject private var history: LiveHistoryViewModel
  @Binding var section: TVLibrarySection
  @FocusState private var railFocus: TVLibrarySection?
  @Environment(\.tvContentFocusRequest) private var focusRequest
  let dependencies: AppDependencies
  let refresh: Int
  let onOpen: (LiveVideoItem) -> Void
  let onPlay: (TVQueueRequest) -> Void

  init(
    dependencies: AppDependencies, refresh: Int, section: Binding<TVLibrarySection>, onOpen: @escaping (LiveVideoItem) -> Void,
    onPlay: @escaping (TVQueueRequest) -> Void
  ) {
    _section = section
    _collections = StateObject(
      wrappedValue: LivePlaylistsViewModel(
        playlistsService: dependencies.playlistsService,
        libraryService: dependencies.libraryService,
        reactions: dependencies.videoReactions
      )
    )
    _history = StateObject(
      wrappedValue: LiveHistoryViewModel(service: dependencies.historyService, watchProgress: dependencies.watchProgress)
    )
    self.dependencies = dependencies
    self.refresh = refresh
    self.onOpen = onOpen
    self.onPlay = onPlay
  }

  var body: some View {
    HStack(alignment: .top, spacing: 72) {
      rail
      ScrollView(.vertical) {
        content
          .padding(.vertical, 24)
      }
      .scrollClipDisabled()
      .tvReportsScroll()
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
      .focusSection()
    }
    .padding(.leading, TVDimens.safeStart)
    .padding(.top, 40)
    .focusSection()
    .defaultFocus($railFocus, section, priority: .userInitiated)
    .onChange(of: focusRequest) { _, _ in railFocus = section }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .tvContentEdges()
    .background(TVPalette.ink.ignoresSafeArea())
    .onChange(of: railFocus) { _, focused in
      if let focused { section = focused }
    }
    .task {
      async let lists: Void = collections.prepare()
      async let watched: Void = history.prepare()
      _ = await (lists, watched)
    }
    .onChange(of: refresh) { _, _ in
      Task {
        async let lists: Void = collections.reload()
        async let watched: Void = history.reload()
        _ = await (lists, watched)
      }
    }
  }

  private var rail: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Library")
        .font(TVType.headline)
        .foregroundStyle(TVPalette.textHigh)
        .padding(.bottom, 28)
      railButton("History", systemImage: "clock.arrow.circlepath", section: .history)
      railButton("Liked videos", systemImage: "hand.thumbsup", section: .favorites)
      railButton("Watch later", systemImage: "bookmark", section: .watchLater)
      ForEach(collections.playlists.filter { $0.videoCount > 0 && $0.name.caseInsensitiveCompare("Watch later") != .orderedSame }) { playlist in
        railButton(LocalizedStringKey(playlist.name), systemImage: "music.note.list", section: .playlist(playlist), verbatim: playlist.name)
      }
      ForEach(collections.saved) { saved in
        railButton(LocalizedStringKey(saved.title), systemImage: "books.vertical", section: .saved(saved), verbatim: saved.title)
      }
    }
    .frame(width: 464, alignment: .leading)
    .focusSection()
  }

  private func railButton(
    _ title: LocalizedStringKey,
    systemImage: String,
    section target: TVLibrarySection,
    verbatim: String? = nil
  ) -> some View {
    Button {
      railFocus = target
    } label: {
      Label {
        if let verbatim { Text(verbatim: verbatim) } else { Text(title) }
      } icon: {
        Image(systemName: systemImage)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .tvRailItem(target, selection: $section, focus: $railFocus)
  }

  @ViewBuilder
  private var content: some View {
    switch section {
    case .history:
      TVLibraryGrid(
        videos: history.items.map(\.video),
        progress: Dictionary(history.items.map { ($0.video.canonicalID, $0.progressFraction) }, uniquingKeysWith: { a, _ in a }),
        isLoading: history.state == .loading && history.items.isEmpty,
        failure: history.errorMessage,
        isLoadingMore: history.isLoadingMore,
        onOpen: onOpen,
        onNearEnd: { Task { await history.loadMore() } },
        onRetry: { Task { await history.reload() } }
      )
    case .favorites:
      collectionGrid(collections.favorites.map(\.video))
    case .watchLater:
      collectionGrid(collections.watchLater.map(\.video))
    case let .playlist(playlist):
      TVLibraryPlaylist(playlist: playlist, service: dependencies.playlistsService, refresh: refresh, onPlay: onPlay)
        .id(playlist.id)
    case let .saved(saved):
      TVLibrarySaved(saved: saved, dependencies: dependencies, onPlay: onPlay)
        .id(saved.id)
    }
  }

  private func collectionGrid(_ videos: [LiveVideoItem]) -> some View {
    TVLibraryGrid(
      videos: videos,
      isLoading: collections.state == .loading && videos.isEmpty,
      failure: collections.errorMessage,
      onOpen: onOpen,
      onRetry: { Task { await collections.reload() } }
    )
  }
}
