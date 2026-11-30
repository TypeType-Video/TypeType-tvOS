import SwiftUI

struct TVSubscriptionsAllFeed: View {
  @ObservedObject var model: LiveSubscriptionsViewModel
  let columns: Int
  let cardWidth: CGFloat
  let onOpen: (LiveVideoItem) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 32) {
      if let hides = model.hidesWatched, !model.videos.isEmpty {
        Button { Task { await model.setHidesWatched(!hides) } } label: {
          Label(hides ? "Show watched videos" : "Hide watched videos", systemImage: hides ? "eye" : "eye.slash")
        }
        .buttonStyle(.tvPill)
        .padding(.horizontal, TVDimens.safeStart)
        .accessibilityIdentifier("tv.subscriptions.watched")
      }
      feed
    }
  }

  @ViewBuilder
  private var feed: some View {
    if model.videos.isEmpty, model.state == .loading || model.state == .idle {
      ProgressView().frame(maxWidth: .infinity).padding(.top, 120)
    } else if case let .failed(message) = model.state, model.videos.isEmpty {
      TVScreenFailure(message: message) { Task { await model.reload() } }
    } else if model.videos.isEmpty {
      TVEmptyPane(systemImage: "play.rectangle.on.rectangle", title: "No videos yet",
                  detail: "New videos from the channels you subscribe to appear here.")
    } else if model.visibleVideos.isEmpty {
      VStack(spacing: 32) {
        TVEmptyPane(systemImage: "checkmark.circle", title: "All caught up",
                    detail: "You watched every video loaded here.")
        if model.canLoadMore { loadMore }
      }
    } else {
      TVVideoGrid(videos: model.visibleVideos, isLoadingMore: model.isLoadingMore, columnCount: columns,
                  cardWidth: cardWidth, progress: { model.watchProgress?.displayFraction(for: $0) }, onOpen: onOpen) {
        if !model.autoLoadPaused { Task { await model.loadMore() } }
      }
      if model.autoLoadPaused { loadMore }
    }
  }

  private var loadMore: some View {
    Button { Task { await model.resumeLoading() } } label: { Label("Load more", systemImage: "arrow.down") }
      .buttonStyle(.tvPill)
      .frame(maxWidth: .infinity)
  }
}
