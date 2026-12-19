import SwiftUI

extension LiveHomeView {
  @ViewBuilder
  var content: some View {
    switch viewModel.state {
    case .idle, .loading:
      loadingView
    case .empty:
      emptyView
    case let .failed(message):
      errorView(message)
    case .loaded:
      feed
    }
  }

  var feed: some View {
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 28) {
        LiveHiddenVideosReader(coordinator.dependencies.hiddenVideos) { hidden in
          let items = viewModel.continueWatching.filter {
            !hidden.hides($0.video) && !hidden.isHidden($0.video, in: .continueWatching)
          }
          if viewModel.showsContinueWatching, !items.isEmpty {
            continueWatchingSection(items)
          }
        }

        if viewModel.showsRecommendations {
          recommendationsSection
        }
      }
      .padding(.horizontal, 16)
      .padding(.vertical, 18)
    }
    .background(LiveThemeBackground().ignoresSafeArea())
    .accessibilityIdentifier("live.home.feed")
    .refreshable {
      pageFeedback.reset()
      await viewModel.reload()
    }
  }

  private func continueWatchingSection(_ items: [LiveHistoryItem]) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Text("Continue watching")
        .font(.headline)
      ScrollView(.horizontal) {
        LazyHStack(alignment: .top, spacing: 14) {
          ForEach(items) { item in
            LiveHistoryCard(
              item: item,
              dependencies: coordinator.dependencies,
              onSelect: { selectedVideo = item.video },
              onChannel: {
                guard !item.channelURL.isEmpty else { return }
                selectedChannelURL = item.channelURL
              },
              removal: LiveVideoRemoval(title: "Remove from Continue watching", systemImage: "eye.slash", role: nil) {
                let dependencies = coordinator.dependencies
                dependencies.videoHider.hide(item.video, from: .continueWatching, toasts: dependencies.toasts)
              }
            )
            .frame(width: 260)
          }
        }
      }
      .scrollIndicators(.hidden)
      .scrollClipDisabled()
    }
  }

  private var loadingView: some View {
    TypeTypeSkeletonList(layout: .cards)
.accessibilityIdentifier("live.home.loading")
  }

  private var emptyView: some View {
    ContentUnavailableView {
      Label("No recommendations yet", systemImage: "sparkles.tv")
    } description: {
      Text(
        viewModel.showsRecommendations || viewModel.showsContinueWatching
          ? "TypeType will personalize this page as this account watches videos."
          : "Home content is hidden by your TypeType settings."
      )
    } actions: {
      Button("Refresh") {
        Task { await viewModel.reload() }
      }
      .liveProminentButton()
    }
    .accessibilityIdentifier("live.home.empty")
  }

  private func errorView(_ message: String) -> some View {
    ContentUnavailableView {
      LiveReactionLabel("Recommendations unavailable")
    } description: {
      Text(message)
    } actions: {
      Button("Try again") {
        Task { await viewModel.reload() }
      }
      .liveProminentButton()
    }
    .accessibilityIdentifier("live.home.error")
  }
}
