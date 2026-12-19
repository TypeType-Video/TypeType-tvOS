import SwiftUI

struct TVScreensaverScreen: View {
  let loadArt: () async -> [LiveVideoItem]
  let onWake: () -> Void
  @AppStorage(TVScreensaver.styleKey) private var style = TVScreensaverStyle.clock
  @AppStorage(TVScreensaver.dimKey) private var dim = 0

  var body: some View {
    ZStack {
      Color.black.ignoresSafeArea()
      if dim < 100 {
        picture
        Color.black.opacity(Double(dim) / 100).ignoresSafeArea()
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .focusable()
    .onTapGesture(perform: onWake)
    .onExitCommand(perform: onWake)
    .onMoveCommand { _ in onWake() }
    .onPlayPauseCommand(perform: onWake)
    .accessibilityElement(children: .combine)
    .accessibilityHint(Text("Press any button to come back."))
    .accessibilityIdentifier("tv.screensaver")
  }

  @ViewBuilder
  private var picture: some View {
    switch style {
    case .clock: TVScreensaverClock()
    case .mascots: TVScreensaverMascots()
    case .logo: TVDrifting { TVBrandLogo(markSize: 120) }
    case .thumbnails: TVScreensaverThumbnails(load: loadArt)
    }
  }
}

private struct TVScreensaverMascots: View {
  var body: some View {
    TVDrifting { LiveReactionView(kind: .loading, height: 360) }
  }
}

private struct TVScreensaverClock: View {
  @State private var offset = CGSize.zero

  var body: some View {
    TimelineView(.everyMinute) { context in
      VStack(spacing: 16) {
        Text(context.date, format: .dateTime.hour().minute())
          .font(.system(size: 220, weight: .thin, design: .rounded))
          .monospacedDigit()
          .foregroundStyle(TVPalette.textHigh)
        Text(context.date, format: .dateTime.weekday(.wide).day().month(.wide))
          .font(TVType.headline)
          .foregroundStyle(TVPalette.textMid)
      }
      .offset(offset)
      .accessibilityElement(children: .combine)
    }
    .task {
      while (try? await Task.sleep(for: .seconds(60))) != nil {
        withAnimation(.easeInOut(duration: 2)) {
          offset = CGSize(width: .random(in: -320...320), height: .random(in: -180...180))
        }
      }
    }
  }
}

struct TVDrifting<Content: View>: View {
  @ViewBuilder let content: () -> Content
  @State private var size = CGSize.zero
  @State private var started = Date.now
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    GeometryReader { proxy in
      TimelineView(.animation(minimumInterval: reduceMotion ? 60 : nil)) { context in
        content()
          .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
          .offset(TVDrift.offset(
            after: context.date.timeIntervalSince(started),
            free: CGSize(width: proxy.size.width - size.width, height: proxy.size.height - size.height)
          ))
      }
    }
    .ignoresSafeArea()
  }
}

enum TVDrift {
  static let pointsPerSecond: Double = 60

  static func offset(after seconds: TimeInterval, free: CGSize) -> CGSize {
    let travelled = max(seconds, 0) * pointsPerSecond
    return CGSize(width: bounce(travelled + free.width / 3, within: free.width), height: bounce(travelled * 0.62, within: free.height))
  }

  private static func bounce(_ travelled: Double, within length: Double) -> Double {
    guard length > 0 else { return 0 }
    let along = travelled.truncatingRemainder(dividingBy: length * 2)
    return along <= length ? along : length * 2 - along
  }
}

private struct TVScreensaverThumbnails: View {
  let load: () async -> [LiveVideoItem]
  @State private var videos: [LiveVideoItem] = []
  @State private var index = 0
  @State private var loaded = false

  private static let corners: [Alignment] = [.bottomLeading, .topTrailing, .bottomTrailing, .topLeading]

  var body: some View {
    ZStack {
      if videos.indices.contains(index) {
        slide(videos[index]).id(index).transition(.opacity)
      } else if loaded {
        TVScreensaverMascots()
      }
    }
    .task {
      videos = await load()
      loaded = true
      while !videos.isEmpty, (try? await Task.sleep(for: .seconds(10))) != nil {
        withAnimation(.easeInOut(duration: 1.2)) { index = (index + 1) % videos.count }
      }
    }
  }

  private func slide(_ video: LiveVideoItem) -> some View {
    TVRemoteImage(url: video.thumbnail, size: .poster, placeholder: false)
      .ignoresSafeArea()
      .overlay { Color.black.opacity(0.35).ignoresSafeArea() }
      .overlay(alignment: Self.corners[index % Self.corners.count]) {
        VStack(alignment: .leading, spacing: 8) {
          Text(verbatim: video.title).font(TVType.headline).foregroundStyle(TVPalette.textHigh).lineLimit(2)
          Text(verbatim: video.uploaderName).font(TVType.meta).foregroundStyle(TVPalette.textMid).lineLimit(1)
        }
        .frame(maxWidth: 900, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 36).padding(.vertical, 28)
        .background(TVPalette.ink.opacity(0.72), in: RoundedRectangle(cornerRadius: TVDimens.panelRadius))
        .padding(60)
      }
  }
}
