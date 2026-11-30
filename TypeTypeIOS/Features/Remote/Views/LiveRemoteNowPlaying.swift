import SwiftUI

struct LiveRemoteNowPlaying: View {
  @Environment(\.themePalette) private var palette
  @ObservedObject var model: LiveRemoteControlModel
  let video: LiveRemoteVideo
  @State private var scrubbing: TimeInterval?

  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      HStack(spacing: 12) {
        LiveRemoteImage(url: URL(string: video.thumbnail))
          .aspectRatio(16 / 9, contentMode: .fill)
          .frame(width: 112, height: 63)
          .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        VStack(alignment: .leading, spacing: 4) {
          Text(verbatim: video.title).font(.subheadline.weight(.semibold)).lineLimit(2)
          if !video.channel.isEmpty {
            Text(verbatim: video.channel).font(.caption).foregroundStyle(.secondary).lineLimit(1)
          }
        }
        Spacer(minLength: 0)
      }
      .accessibilityElement(children: .combine)
      if model.state.durationMs > 0 {
        TimelineView(.periodic(from: .now, by: 1)) { context in
          timeline(position: scrubbing ?? model.position(at: context.date))
        }
      }
      HStack(spacing: 28) {
        control("gobackward.10", Text("Back 10 seconds")) { model.send(.skip(milliseconds: -10_000)) }
        control(model.state.playing ? "pause.fill" : "play.fill", model.state.playing ? Text("Pause") : Text("Play"), large: true) {
          model.send(model.state.playing ? .pause : .play)
        }
        control("goforward.10", Text("Forward 10 seconds")) { model.send(.skip(milliseconds: 10_000)) }
      }
      .frame(maxWidth: .infinity)
    }
    .padding(16)
    .background(palette.rowBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    .accessibilityIdentifier("live.remote.now-playing")
  }

  private func timeline(position: TimeInterval) -> some View {
    let duration = TimeInterval(model.state.durationMs) / 1_000
    return VStack(spacing: 4) {
      Slider(
        value: Binding(get: { min(position, duration) }, set: { scrubbing = $0 }),
        in: 0...max(duration, 1)
      ) { editing in
        guard !editing, let target = scrubbing else { return }
        model.send(.seek(positionMs: Int64(target * 1_000)))
        scrubbing = nil
      }
      .accessibilityLabel(Text("Position on the TV"))
      HStack {
        Text(LivePlaybackChapterNavigator.clockText(seconds: Int(position)))
        Spacer()
        Text(LivePlaybackChapterNavigator.clockText(seconds: Int(duration)))
      }
      .font(.caption2.monospacedDigit())
      .foregroundStyle(.secondary)
    }
  }

  private func control(_ symbol: String, _ label: Text, large: Bool = false, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Image(systemName: symbol)
        .font(large ? .title.weight(.semibold) : .title3.weight(.semibold))
        .frame(width: large ? 64 : 48, height: large ? 64 : 48)
        .background(large ? AnyShapeStyle(Color.accentColor.opacity(0.18)) : AnyShapeStyle(Color.clear), in: Circle())
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
  }
}
