import SwiftUI

extension LiveSubscriptionsView {
  var videoFeed: some View {
    LiveHiddenVideosReader(coordinator.dependencies.hiddenVideos) { hidden in
      videoFeed(hidden.visible(viewModel.visibleVideos, in: .subscriptions))
    }
  }

  private func videoFeed(_ visibleVideos: [LiveVideoItem]) -> some View {
    Group {
      if viewModel.visibleVideos.isEmpty, !viewModel.videos.isEmpty, viewModel.hidesWatched == true {
        ContentUnavailableView {
          Label("All caught up", systemImage: "checkmark.circle")
        } description: {
          Text("You watched every video loaded here.")
        } actions: {
          Button("Show watched videos") { Task { await viewModel.setHidesWatched(false) } }
          if viewModel.canLoadMore { Button("Load more") { Task { await viewModel.resumeLoading() } } }
        }
        .liveThemedEmptyState()
      } else if visibleVideos.isEmpty {
        ContentUnavailableView(
          "No subscription videos",
          systemImage: "bell.slash",
          description: Text("Subscribe to a channel to build this feed.")
        ).liveThemedEmptyState()
      } else {
        LiveFeedNewsScroll(viewModel: viewModel, hidden: coordinator.dependencies.hiddenVideos) {
          LazyVGrid(columns: columns, alignment: .leading, spacing: 24) {
            ForEach(visibleVideos) { video in
              LiveVideoCard(
                video: video,
                deArrowStore:
                  coordinator.dependencies.deArrowStore,
                onChannel: {
                  guard !video.uploaderURL.isEmpty else { return }
                  selectedVideoChannelURL = video.uploaderURL
                },
                action: { selectedVideo = video }
              )
              .liveVideoQuickActions(
                video: video,
                dependencies: coordinator.dependencies,
                onOpenChannel: {
                  guard !video.uploaderURL.isEmpty else { return }
                  selectedVideoChannelURL = video.uploaderURL
                },
                removal: LiveVideoRemoval(title: "Hide from Subscriptions", systemImage: "eye.slash", role: nil) {
                  let dependencies = coordinator.dependencies
                  dependencies.videoHider.hide(video, from: .subscriptions, toasts: dependencies.toasts)
                }
              )
            }
            LiveIncrementalLoadingTrigger(
              canLoadMore: viewModel.canLoadMore && !viewModel.autoLoadPaused,
              isLoading: viewModel.isLoadingMore,
              label: "Loading more subscriptions",
              identifier: "live.subscriptions.loading-more"
            ) {
              Task { await viewModel.loadMore() }
            }
            if viewModel.autoLoadPaused {
              Button("Load more") { Task { await viewModel.resumeLoading() } }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity)
                .accessibilityIdentifier("live.subscriptions.load-more")
            }
          }
          .padding(16)
        }
        .refreshable { await Task { await viewModel.reload() }.value }
      }
    }
    .background(LiveThemeBackground().ignoresSafeArea())
  }

  @ViewBuilder
  var watchedToggle: some View {
    if viewModel.section == .videos, let hides = viewModel.hidesWatched {
      Button { Task { await viewModel.setHidesWatched(!hides) } } label: {
        Image(systemName: hides ? "eye.slash" : "eye")
      }
      .accessibilityLabel(hides ? Text("Show watched videos") : Text("Hide watched videos"))
      .accessibilityIdentifier("live.subscriptions.watched")
    }
  }
}
