import SwiftUI

struct TVVideoCard: View {
  let video: LiveVideoItem
  var progress: Double?
  var width: CGFloat = 392
  let onOpen: () -> Void
  var onFocus: (Bool) -> Void = { _ in }
  var externalFocus: FocusState<Bool>.Binding?
  @FocusState private var focused: Bool
  @State private var menuOpenedAt: Date?
  @Environment(\.livePrewarm) private var prewarm
  @Environment(\.tvHomePreviews) private var homePreviews
  @Environment(\.tvFocusTarget) private var focusTarget
  @Environment(\.tvServices) private var services
  @State private var prewarmTask: Task<Void, Never>?

  private func takeFocus() {
    if let externalFocus { externalFocus.wrappedValue = true } else { focused = true }
  }

  private var isFocused: Bool { externalFocus?.wrappedValue ?? focused }

  var body: some View {
    VStack(alignment: .leading, spacing: 20) {
      Button {
        if !TVVideoMenuTarget.swallowsRelease(menuOpenedAt) { onOpen() }
      } label: {
        TVCardThumbnail(video: video, progress: progress, width: width)
      }
      .buttonStyle(.card)
      .focused(externalFocus ?? $focused)
      .tvVideoMenu(video, openedAt: $menuOpenedAt) {
        takeFocus()
      }
      .onChange(of: focusTarget) { _, target in if target == video.canonicalID { takeFocus() } }
      .onChange(of: focused) { _, value in onFocus(value) }
      .onChange(of: isFocused) { _, value in schedulePrewarm(value) }
      .onDisappear { prewarmTask?.cancel() }
      .accessibilityLabel(Text(verbatim: video.cardDescription(services)))
      VStack(alignment: .leading, spacing: 4) {
        Text(verbatim: video.title)
          .font(TVType.title)
          .foregroundStyle(TVPalette.textHigh)
          .lineLimit(1)
        Text(verbatim: meta)
          .font(TVType.meta)
          .foregroundStyle(TVPalette.textMid)
          .lineLimit(1)
      }
      .frame(width: width, alignment: .leading)
      .accessibilityHidden(true)
    }
  }

  private var meta: String {
    var count = ""
    if video.viewCount > 0 {
      count = video.isLive
        ? String(localized: "\(video.viewCount.formatted(.number.notation(.compactName))) watching")
        : LiveVideoMetadataFormatter.views(video.viewCount)
    }
    let age = video.isLive ? "" : LiveVideoMetadataFormatter.publication(video)
    return [video.uploaderName, count, age].filter { !$0.isEmpty }.joined(separator: " · ")
  }
}

extension TVVideoCard {
  private func schedulePrewarm(_ focused: Bool) {
    prewarmTask?.cancel()
    prewarmTask = nil
    guard focused, !video.isLive, !video.url.isEmpty, let prewarm else { return }
    let isYouTube = video.url.contains("youtube.com") || video.url.contains("youtu.be")
    if isYouTube, homePreviews { return }
    let delay: Duration = .milliseconds(isYouTube ? 600 : 250)
    let video = video
    prewarmTask = Task { @MainActor in
      try? await Task.sleep(for: delay)
      if !Task.isCancelled { prewarm(video) }
    }
  }
}

struct TVShelfRow: View {
  let shelf: LiveHomeShelf
  let onOpen: (LiveVideoItem) -> Void
  var onFocusVideo: (LiveVideoItem) -> Void = { _ in }
  var firstCardFocus: FocusState<Bool>.Binding?

  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      Text(verbatim: shelf.title.uppercased())
        .font(TVType.label)
        .tracking(3.6)
        .foregroundStyle(TVPalette.textMid)
        .padding(.leading, TVDimens.safeStart)
      ScrollView(.horizontal) {
        LazyHStack(alignment: .top, spacing: 40) {
          ForEach(shelf.videos) { video in
            TVVideoCard(
              video: video,
              progress: shelf.progress[video.canonicalID],
              onOpen: { onOpen(video) },
              onFocus: { if $0 { onFocusVideo(video) } },
              externalFocus: video.id == shelf.videos.first?.id ? firstCardFocus : nil
            )
          }
        }
        .padding(.horizontal, TVDimens.safeStart)
        .padding(.vertical, 24)
      }
      .scrollClipDisabled()
    }
    .environment(\.tvMenuPlace, LiveHiddenPlace(shelfID: shelf.id))
    .focusSection()
  }
}

private struct TVHomePreviewsKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  var tvHomePreviews: Bool {
    get { self[TVHomePreviewsKey.self] }
    set { self[TVHomePreviewsKey.self] = newValue }
  }
}
