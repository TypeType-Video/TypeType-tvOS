import SwiftUI

// The feed keeps its place while newer videos wait behind a button at its top.
struct LiveFeedNewsScroll<Content: View>: View {
  @ObservedObject var viewModel: LiveSubscriptionsViewModel
  @ObservedObject var hidden: LiveHiddenVideos
  @ViewBuilder let content: Content
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private static var top: String { "live.subscriptions.top" }
  private static var space: String { "live.subscriptions.scroll" }

  private var count: Int {
    hidden.visible(viewModel.visibleNews, in: .subscriptions).count
  }

  var body: some View {
    ScrollViewReader { proxy in
      ScrollView {
        content
          .id(Self.top)
          .background(
            GeometryReader { geometry in
              Color.clear.preference(key: LiveWatchScrollOffsetKey.self, value: geometry.frame(in: .named(Self.space)).minY)
            }
          )
      }
      .coordinateSpace(name: Self.space)
      .accessibilityIdentifier("live.subscriptions.videos")
      .liveScrolledState { viewModel.isAtTop = !$0 }
      .overlay(alignment: .top) {
        if count > 0, let news = viewModel.news {
          button(news.title(count: count)) {
            viewModel.showNews()
            withAnimation(reduceMotion ? nil : .smooth) { proxy.scrollTo(Self.top, anchor: .top) }
          }
        }
      }
      .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: count)
    }
    .task(id: scenePhase) {
      if scenePhase == .active { await viewModel.watchForNews() }
    }
    .onChange(of: count) { _, count in
      guard count > 0, let news = viewModel.news else { return }
      AccessibilityNotification.Announcement(news.title(count: count)).post()
    }
  }

  private func button(_ title: String, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Label { Text(verbatim: title) } icon: { Image(systemName: "arrow.up") }
        .font(.subheadline.weight(.semibold))
    }
    .liveProminentButton()
    .buttonBorderShape(.capsule)
    .shadow(color: .black.opacity(0.2), radius: 8, y: 3)
    .padding(.top, 10)
    .transition(.move(edge: .top).combined(with: .opacity))
    .accessibilityHint("Goes back to the top of the list")
    .accessibilityIdentifier("live.subscriptions.news")
  }
}
