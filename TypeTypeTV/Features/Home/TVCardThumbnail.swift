import SwiftUI

struct TVCardThumbnail: View {
  let video: LiveVideoItem
  let progress: Double?
  let width: CGFloat
  @Environment(\.tvServices) private var services

  var body: some View {
    TVRemoteImage(url: video.thumbnail)
      .frame(width: width, height: width * 9 / 16)
      .overlay(alignment: .topLeading) { state.padding(14) }
      .overlay(alignment: .topTrailing) { service.padding(14) }
      .overlay(alignment: .bottomTrailing) { duration.padding(14) }
      .overlay(alignment: .bottomLeading) { progressLine }
  }

  @ViewBuilder
  private var state: some View {
    if video.isLive {
      badge("LIVE", fill: TVPalette.live)
    } else if video.isShortFormContent {
      badge("SHORT", fill: TVPalette.accent)
    } else if video.isPostLive {
      badge("STREAMED", fill: Self.shade)
    }
  }

  @ViewBuilder
  private var service: some View {
    if let service = video.namedService(services) {
      Text(verbatim: service.name)
        .modifier(TVCardBadge(fill: Self.shade))
    }
  }

  @ViewBuilder
  private var duration: some View {
    if !video.isLive, video.duration > 0 {
      Text(verbatim: LiveVideoMetadataFormatter.duration(video.duration))
        .modifier(TVCardBadge(fill: Self.shade))
    }
  }

  @ViewBuilder
  private var progressLine: some View {
    if let progress, progress > 0 {
      Rectangle().fill(TVPalette.accent).frame(width: width * min(progress, 1), height: 6)
    }
  }

  private func badge(_ text: LocalizedStringKey, fill: Color) -> some View {
    Text(text).modifier(TVCardBadge(fill: fill))
  }

  private static let shade = Color.black.opacity(0.72)
}

private struct TVCardBadge: ViewModifier {
  let fill: Color

  func body(content: Content) -> some View {
    content
      .font(TVType.label)
      .foregroundStyle(TVPalette.textHigh)
      .lineLimit(1)
      .padding(.horizontal, 12)
      .padding(.vertical, 6)
      .background(fill, in: RoundedRectangle(cornerRadius: 8))
  }
}

extension LiveVideoItem {
  @MainActor
  func namedService(_ services: LiveServiceSelection?) -> VideoService? {
    guard let service = services?.service(hosting: url) ?? VideoService.hosting(url), service.id != 0 else { return nil }
    return service
  }

  @MainActor
  func cardDescription(_ services: LiveServiceSelection?) -> String {
    let state = isLive ? String(localized: "Live") : isPostLive ? String(localized: "Past live stream") : ""
    return [title, uploaderName, state, namedService(services)?.name ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
  }
}
