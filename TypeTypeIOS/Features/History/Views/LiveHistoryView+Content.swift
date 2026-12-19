import SwiftUI

extension LiveHistoryView {
  @ViewBuilder
  var content: some View {
    switch viewModel.state {
    case .idle, .loading:
      TypeTypeSkeletonList(layout: .rows, count: 8)
    case let .failed(message):
      ContentUnavailableView {
        LiveReactionLabel("History unavailable")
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

  @ViewBuilder
  private var loadedContent: some View {
    if viewModel.items.isEmpty {
      ContentUnavailableView(
        viewModel.query.isEmpty ? "No watch history" : "No results",
        systemImage: "clock.arrow.circlepath",
        description: Text(
          viewModel.query.isEmpty
            ? "Videos you watch will appear here."
            : "Try another search or date."
        )
      ).liveThemedEmptyState()
    } else {
      ScrollView {
        LiveHistoryFilterBar(
          filter: viewModel.filter,
          count: viewModel.items.count,
          onSelect: viewModel.setFilter,
          onOlder: { choosesDate = true }
        )
        LazyVGrid(columns: columns, alignment: .leading, spacing: 22) {
          ForEach(viewModel.items) { item in
            LiveHistoryCard(
              item: item,
              dependencies: coordinator.dependencies,
              onSelect: { selectedVideo = item.video },
              onChannel: {
                guard !item.channelURL.isEmpty else { return }
                selectedChannelURL = item.channelURL
              },
              removal: LiveVideoRemoval(title: "Remove from history") { pendingRemoval = item }
            )
            .popover(
              isPresented: Binding(
                get: { pendingRemoval?.id == item.id },
                set: { if !$0 { pendingRemoval = nil } }
              ),
              attachmentAnchor: .point(.init(x: 0.5, y: 1.0)),
              arrowEdge: .top
            ) {
              LiveConfirmCard(
                title: "Remove from history?",
                confirmTitle: "Remove"
              ) {
                guard let item = pendingRemoval else { return }
                pendingRemoval = nil
                Task { await viewModel.remove(item) }
              }
            }
          }
          LiveIncrementalLoadingTrigger(
            canLoadMore: viewModel.canLoadMore,
            isLoading: viewModel.isLoadingMore,
            label: "Loading more history",
            identifier: "live.history.loading-more"
          ) {
            Task { await viewModel.loadMore() }
          }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 30)
      }
      .refreshable { await viewModel.reload() }
      .background(LiveThemeBackground().ignoresSafeArea())
    }
  }

  private var columns: [GridItem] {
    [
      GridItem(
        .adaptive(minimum: 330, maximum: 520),
        spacing: 18,
        alignment: .top
      ),
    ]
  }

  var errorBinding: Binding<Bool> {
    Binding(
      get: { viewModel.errorMessage != nil },
      set: { if !$0 { viewModel.dismissError() } }
    )
  }
}
