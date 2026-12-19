import SwiftUI

extension LiveHomeView {
  var recommendationsSection: some View {
    VStack(alignment: .leading, spacing: 14) {
      recommendationsTitle

      if viewModel.isPreparing {
        preparation
      }

      LiveHiddenVideosReader(coordinator.dependencies.hiddenVideos) { hidden in
        let videos = hidden.visible(viewModel.videos)
        if viewModel.offersCategories, layout == .categories {
          LiveRecommendationShelves(shelves: viewModel.shelves(of: videos), content: recommendation)
        } else {
          grid(videos)
        }
      }

      LiveIncrementalLoadingTrigger(
        canLoadMore: viewModel.canLoadMore,
        isLoading: viewModel.isLoadingMore,
        label: "Loading more recommendations",
        identifier: "live.home.loading-more"
      ) {
        Task { await viewModel.loadMore() }
      }

      if viewModel.offersNotInterested, pageFeedback.isAvailable, !viewModel.canLoadMore, !viewModel.videos.isEmpty {
        LivePageFeedbackRow(model: pageFeedback)
      }
    }
    .animation(.smooth(duration: 0.25), value: refusals.states)
  }

  private var recommendationsTitle: some View {
    HStack {
      Text(viewModel.showsTrending ? "Trending" : "Recommended")
        .font(.headline)
      Spacer()
      if viewModel.offersCategories {
        Menu {
          Picker("Home page layout", selection: $layout) {
            ForEach(LiveHomeLayout.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
          }
        } label: {
          Image(systemName: layout.symbol)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Home page layout")
        .accessibilityValue(Text(layout.title))
        .accessibilityIdentifier("live.home.layout")
      }
    }
  }

  private func grid(_ videos: [LiveVideoItem]) -> some View {
    LazyVGrid(
      columns: [GridItem(.adaptive(minimum: 330, maximum: 520), spacing: 22, alignment: .top)],
      alignment: .leading,
      spacing: 24
    ) {
      ForEach(videos) { recommendation($0) }
    }
  }

  @ViewBuilder
  private func recommendation(_ video: LiveVideoItem) -> some View {
    if let refusal = refusals.state(for: video) {
      // Drawn over an invisible copy of the card: the grid keeps its row heights and nothing jumps.
      LiveVideoCard(video: video, deArrowStore: coordinator.dependencies.deArrowStore, action: {})
        .environment(\.liveSettledPrefetch, nil)
        .hidden()
        .accessibilityHidden(true)
        .overlay {
          LiveRefusedRecommendationCard(
            state: refusal,
            videoTitle: coordinator.dependencies.deArrowStore.branding(for: video).title,
            onExplain: { reason in Task { await explainRefusal(video, reason: reason) } },
            onUndo: { Task { await undoRefusal(video) } }
          )
        }
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    } else {
      recommendationCard(video)
        .transition(.opacity)
    }
  }

  private var preparation: some View {
    HStack(spacing: 12) {
      ProgressView()
      Text("Your home page is being prepared. It will show up by itself.")
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(.vertical, 12)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("live.home.preparing")
  }

  private func recommendationCard(
    _ video: LiveVideoItem
  ) -> some View {
    LiveVideoCard(
      video: video,
      deArrowStore: coordinator.dependencies.deArrowStore,
      onChannel: {
        guard !video.uploaderURL.isEmpty else { return }
        selectedChannelURL = video.uploaderURL
      },
      action: {
        selectedVideo = video
      }
    )
    .liveVideoQuickActions(
      video: video,
      dependencies: coordinator.dependencies,
      onOpenChannel: {
        guard !video.uploaderURL.isEmpty else { return }
        selectedChannelURL = video.uploaderURL
      },
      onNotInterested: viewModel.offersNotInterested && refusals.isAvailable
        ? { Task { await refuse(video) } }
        : nil
    )
  }

  private func refuse(_ video: LiveVideoItem) async {
    if let failure = await refusals.refuse(video) {
      toasts?.show(failure, tone: .failure)
    }
  }

  private func explainRefusal(_ video: LiveVideoItem, reason: LiveRefusalReason) async {
    if let failure = await refusals.explain(video, reason: reason) {
      toasts?.show(failure, tone: .failure)
    }
  }

  private func undoRefusal(_ video: LiveVideoItem) async {
    if let failure = await refusals.undo(video) {
      toasts?.show(failure, tone: .failure)
    }
  }
}
