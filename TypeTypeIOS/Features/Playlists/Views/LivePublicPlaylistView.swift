import SwiftUI

struct LivePublicPlaylistView: View {
  let dependencies: AppDependencies
  @StateObject var viewModel: LivePublicPlaylistViewModel
  @State var selectedVideo: LiveVideoItem?
  @State var selectedChannelURL: String?

  init(
    playlist: LivePlaylistResult,
    dependencies: AppDependencies
  ) {
    self.dependencies = dependencies
    _viewModel = StateObject(
      wrappedValue: LivePublicPlaylistViewModel(
        playlist: playlist,
        service: dependencies.playlistsService
      )
    )
  }

  var body: some View {
    content
      .loadsWatchProgress(viewModel.videos)
      .liveLibrarySectionSwipe()
      .navigationTitle("Playlist")
      .navigationBarTitleDisplayMode(.inline)
      .onChange(of: selectedVideo) { _, video in
        guard let video else { return }
        selectedVideo = nil
        dependencies.playbackCoordinator.open(video)
      }
      .navigationDestination(item: $selectedChannelURL) { channelURL in
        LiveChannelView(
          channelURL: channelURL,
          dependencies: dependencies
        )
      }
      .task { await viewModel.prepare() }
      .alert("Playlist", isPresented: errorBinding) {
        Button("OK") { viewModel.dismissError() }
      } message: {
        Text(viewModel.errorMessage ?? "")
      }
      .accessibilityIdentifier("live.public-playlist.screen")
  }

  @ViewBuilder
  private var content: some View {
    switch viewModel.state {
    case .idle, .loading:
      TypeTypeSkeletonList(layout: .rows, count: 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    case let .failed(message):
      ContentUnavailableView {
        LiveReactionLabel("Playlist unavailable")
      } description: {
        Text(message)
      } actions: {
        Button("Try again") {
          Task { await viewModel.reload() }
        }
      }
    case .loaded:
      loadedContent
    }
  }

  private var loadedContent: some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 24) {
        LivePublicPlaylistHeader(
          playlist: viewModel.playlist,
          isSaved: viewModel.savedID != nil,
          isPreparingPlayback: viewModel.isPreparingPlayback,
          onPlayAll: {
            startPlayback()
          },
          onShuffle: {
            Task { await startShuffled() }
          },
          onToggleSaved: {
            Task { await viewModel.toggleSaved() }
          }
        )
        if viewModel.videos.isEmpty {
          ContentUnavailableView(
            "No videos",
            systemImage: "rectangle.stack"
          ).liveThemedEmptyState()
          .frame(maxWidth: .infinity)
          .padding(.top, 50)
        } else {
          LazyVGrid(columns: columns, alignment: .leading, spacing: 24) {
            LiveHiddenVideosReader(dependencies.hiddenVideos) { hidden in
              ForEach(hidden.visible(viewModel.videos)) { video in
                LiveVideoCard(
                  video: video,
                  deArrowStore: dependencies.deArrowStore,
                  onChannel: {
                    guard !video.uploaderURL.isEmpty else { return }
                    selectedChannelURL = video.uploaderURL
                  },
                  action: { startPlayback(from: video) }
                )
                .liveVideoQuickActions(
                  video: video,
                  dependencies: dependencies,
                  onOpenChannel: {
                    guard !video.uploaderURL.isEmpty else { return }
                    selectedChannelURL = video.uploaderURL
                  }
                )
              }
            }
            LiveIncrementalLoadingTrigger(
              canLoadMore: viewModel.canLoadMore,
              isLoading: viewModel.isLoadingMore,
              label: "Loading more playlist videos",
              identifier: "live.public-playlist.loading-more"
            ) {
              Task { await viewModel.loadMore() }
            }
          }
        }
      }
      .padding(16)
    }
    .refreshable { await viewModel.reload() }
    .background(LiveThemeBackground().ignoresSafeArea())
  }

  private var columns: [GridItem] {
    [
      GridItem(
        .adaptive(minimum: 330, maximum: 520),
        spacing: 22,
        alignment: .top
      ),
    ]
  }

  private var errorBinding: Binding<Bool> {
    Binding(
      get: { viewModel.errorMessage != nil },
      set: { if !$0 { viewModel.dismissError() } }
    )
  }

  private func startPlayback(from video: LiveVideoItem? = nil) {
    let hidden = dependencies.hiddenVideos
    selectedVideo = dependencies.playbackCoordinator.startQueue(
      title: viewModel.playlist.title,
      videos: hidden.visible(viewModel.videos),
      startingAt: video,
      shuffle: false,
      more: viewModel.queueSource(keeping: hidden.visible)
    )
  }

  private func startShuffled() async {
    guard let videos = await viewModel.videosForPlayback() else { return }
    selectedVideo = dependencies.playbackCoordinator.startQueue(
      title: viewModel.playlist.title,
      videos: dependencies.hiddenVideos.visible(videos),
      shuffle: true
    )
  }
}
