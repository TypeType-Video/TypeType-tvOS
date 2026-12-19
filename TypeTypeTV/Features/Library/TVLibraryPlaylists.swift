import SwiftUI

struct TVLibraryPlaylist: View {
  @StateObject private var model: LivePlaylistDetailViewModel
  let playlist: LivePlaylist
  let refresh: Int
  let onPlay: (TVQueueRequest) -> Void

  init(playlist: LivePlaylist, service: LivePlaylistsServiceProtocol, refresh: Int, onPlay: @escaping (TVQueueRequest) -> Void) {
    _model = StateObject(wrappedValue: LivePlaylistDetailViewModel(id: playlist.id, seed: playlist, service: service))
    self.playlist = playlist
    self.refresh = refresh
    self.onPlay = onPlay
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 32) {
      if !model.videos.isEmpty {
        HStack(spacing: 20) {
          TVPlaylistPlayButtons(onPlay: { onPlay(queue()) }, onShuffle: { onPlay(queue(shuffle: true)) })
        }
        .focusSection()
      }
      TVLibraryGrid(
        videos: model.videos.map(\.video),
        isLoading: model.state == .loading && model.videos.isEmpty,
        failure: model.errorMessage,
        onOpen: { onPlay(queue(from: $0)) },
        onRetry: { Task { await model.reload() } }
      )
    }
    .environment(\.tvMenuPlaylist, TVMenuPlaylist(id: playlist.id, name: playlist.name) { _ in
      Task { await model.reload() }
    })
    .task { await model.prepare() }
    .onChange(of: refresh) { _, _ in Task { await model.reload() } }
  }

  private func queue(from video: LiveVideoItem? = nil, shuffle: Bool = false) -> TVQueueRequest {
    TVQueueRequest(title: playlist.name, videos: model.videos.map(\.video), start: video, shuffle: shuffle)
  }
}

struct TVLibrarySaved: View {
  @StateObject private var model: LivePublicPlaylistViewModel
  private let hidden: LiveHiddenVideos
  let onPlay: (TVQueueRequest) -> Void

  init(saved: LiveSavedPlaylist, dependencies: AppDependencies, onPlay: @escaping (TVQueueRequest) -> Void) {
    _model = StateObject(wrappedValue: LivePublicPlaylistViewModel(
      playlist: LivePlaylistResult(
        id: saved.publicPlaylistID, title: saved.title, url: saved.url, thumbnailURL: saved.thumbnailURL,
        uploaderName: saved.uploaderName, streamCount: saved.streamCount, playlistType: saved.playlistType
      ),
      service: dependencies.playlistsService
    ))
    hidden = dependencies.hiddenVideos
    self.onPlay = onPlay
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 32) {
      if !model.videos.isEmpty {
        HStack(spacing: 20) {
          TVPlaylistPlayButtons(
            isPreparing: model.isPreparingPlayback,
            onPlay: { onPlay(model.queue(hidden: hidden)) },
            onShuffle: { Task { if let queue = await model.shuffledQueue(hidden: hidden) { onPlay(queue) } } }
          )
        }
        .focusSection()
      }
      TVLibraryGrid(
        videos: model.videos,
        isLoading: model.state == .loading && model.videos.isEmpty,
        failure: model.errorMessage,
        isLoadingMore: model.isLoadingMore,
        onOpen: { onPlay(model.queue(from: $0, hidden: hidden)) },
        onNearEnd: { Task { await model.loadMore() } },
        onRetry: { Task { await model.reload() } }
      )
    }
    .task { await model.prepare() }
  }
}
