import SwiftUI

struct TVFeedNewsButton: View {
  @ObservedObject var model: LiveSubscriptionsViewModel
  @ObservedObject var hidden: LiveHiddenVideos
  let onShow: () -> Void

  var body: some View {
    if let title = model.newsTitle(hidden) {
      Button(action: onShow) { Label { Text(verbatim: title) } icon: { Image(systemName: "arrow.up") } }
        .buttonStyle(.tvPillEmphasized)
        .accessibilityHint(Text("Shows them at the top of the list"))
        .accessibilityIdentifier("tv.subscriptions.news")
        .onAppear { AccessibilityNotification.Announcement(title).post() }
    }
  }
}

private struct TVFeedNewsReminder: ViewModifier {
  @ObservedObject var model: LiveSubscriptionsViewModel
  @ObservedObject var hidden: LiveHiddenVideos
  let allowed: Bool
  @State private var isDeep = false
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func body(content: Content) -> some View {
    tracked(content)
      .overlay(alignment: .top) {
        if allowed, isDeep, let title = model.newsTitle(hidden) {
          HStack(spacing: 16) {
            Image(systemName: "arrow.up").foregroundStyle(TVPalette.accentSoft)
            Text(verbatim: title).foregroundStyle(TVPalette.textHigh)
            Text("Go back up to see them").foregroundStyle(TVPalette.textMid)
          }
          .font(TVType.meta)
          .padding(.horizontal, 32)
          .padding(.vertical, 18)
          .background(TVPalette.surface.opacity(0.94), in: Capsule())
          .overlay(Capsule().strokeBorder(TVPalette.outline, lineWidth: 1))
          .accessibilityElement(children: .combine)
          .accessibilityIdentifier("tv.subscriptions.news-reminder")
          .transition(.opacity)
        }
      }
      .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: isDeep)
  }

  @ViewBuilder
  private func tracked(_ content: Content) -> some View {
    if #available(tvOS 18.0, *) {
      content.onScrollGeometryChange(for: CGFloat.self) {
        min(max($0.contentOffset.y + $0.contentInsets.top, 0), Self.deep)
      } action: { _, offset in
        model.isAtTop = offset < 40
        isDeep = offset >= Self.deep
      }
    } else {
      content
    }
  }

  private static let deep: CGFloat = 600
}

extension View {
  func tvFeedNewsReminder(_ model: LiveSubscriptionsViewModel, hidden: LiveHiddenVideos, allowed: Bool) -> some View {
    modifier(TVFeedNewsReminder(model: model, hidden: hidden, allowed: allowed))
  }
}

private extension LiveSubscriptionsViewModel {
  func newsTitle(_ hidden: LiveHiddenVideos) -> String? {
    let count = hidden.visible(visibleNews, in: .subscriptions).count
    return count > 0 ? news?.title(count: count) : nil
  }
}
