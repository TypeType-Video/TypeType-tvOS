import SwiftUI

struct TVSubscriptionsAllFeed: View {
  @ObservedObject var model: LiveSubscriptionsViewModel
  @ObservedObject var hidden: LiveHiddenVideos
  @StateObject private var hold = TVHiddenPlaceHold()
  @Environment(\.tvVideoMenuShown) private var menuShown
  @Environment(\.scenePhase) private var scenePhase
  @State private var newsFocus: String?
  let columns: Int
  let cardWidth: CGFloat
  let onOpen: (LiveVideoItem) -> Void

  private var videos: [LiveVideoItem] { hold.visible(model.visibleVideos, in: .subscriptions, hidden: hidden) }

  var body: some View {
    VStack(alignment: .leading, spacing: 32) {
      HStack(spacing: 24) {
        TVFeedNewsButton(model: model, hidden: hidden, onShow: showNews)
        TVSubscriptionGroupMenu(model: model)
        if let hides = model.hidesWatched, !model.videos.isEmpty {
          Button { Task { await model.setHidesWatched(!hides) } } label: {
            Label(hides ? "Show watched videos" : "Hide watched videos", systemImage: hides ? "eye" : "eye.slash")
          }
          .buttonStyle(.tvPill)
          .accessibilityIdentifier("tv.subscriptions.watched")
        }
      }
      .padding(.horizontal, TVDimens.safeStart)
      feed.environment(\.tvMenuPlace, .subscriptions)
        .environment(\.tvFocusTarget, newsFocus ?? hold.focusTarget(in: .subscriptions))
    }
    .onChange(of: menuShown) { _, shown in hold.menuChanged(shown, hidden: hidden, lists: [.subscriptions: model.visibleVideos]) }
    .task(id: NewsWatch(active: scenePhase == .active, loaded: model.state == .loaded, filter: model.filter)) {
      if scenePhase == .active { await model.watchForNews() }
    }
  }

  private func showNews() {
    model.showNews()
    Task {
      guard (try? await Task.sleep(for: .milliseconds(150))) != nil else { return }
      newsFocus = videos.first?.canonicalID
      guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return }
      newsFocus = nil
    }
  }

  @ViewBuilder
  private var feed: some View {
    if model.videos.isEmpty, model.state == .loading || model.state == .idle {
      if let wait = model.feedWait {
        TVSubscriptionsWaiting(wait: wait, channels: model.channels)
      } else {
        ProgressView().frame(maxWidth: .infinity).padding(.top, 120)
      }
    } else if case let .failed(message) = model.state, model.videos.isEmpty {
      TVScreenFailure(message: message) { Task { await model.reload() } }
    } else if model.videos.isEmpty {
      TVEmptyPane(systemImage: "play.rectangle.on.rectangle", title: "No videos yet",
                  detail: "New videos from the channels you subscribe to appear here.")
    } else if videos.isEmpty {
      VStack(spacing: 32) {
        TVEmptyPane(systemImage: "checkmark.circle", title: "All caught up",
                    detail: "You watched every video loaded here.")
        if model.canLoadMore { loadMore }
      }
    } else {
      TVVideoGrid(videos: videos, isLoadingMore: model.isLoadingMore, columnCount: columns,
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

private struct NewsWatch: Hashable {
  let active: Bool
  let loaded: Bool
  let filter: LiveSubscriptionFilter
}
