import AVFoundation
import SwiftUI
import TypeTypePlayerKit

struct TVPlaybackStats: View {
  @ObservedObject var controller: LivePlayerController
  @State private var buffer: TimeInterval = 0
  @State private var report: VideoPlaybackReport?

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      line("Video", video)
      if let report, report.usesDecoder {
        line("Dropped", "\(report.droppedFrames + report.failedFrames) / \(report.shownFrames)\(report.isHDR ? "  HDR" : "")")
      }
      line("Audio", audio)
      line("Buffer", String(format: "%.1f s", buffer))
      line("Speed", "\(controller.playbackRate.formatted())x")
    }
    .font(.system(size: 26, weight: .medium, design: .monospaced))
    .foregroundStyle(TVPalette.textHigh)
    .padding(.horizontal, 32).padding(.vertical, 24)
    .background(TVPalette.ink.opacity(0.8), in: RoundedRectangle(cornerRadius: TVDimens.panelRadius))
    .task {
      while !Task.isCancelled {
        if let native = controller.nativePlayback {
          buffer = await native.player.bufferedAhead()
          report = await native.player.videoReport()
        } else {
          buffer = Self.bufferedAhead(controller.player)
          report = nil
        }
        guard (try? await Task.sleep(for: .milliseconds(500))) != nil else { return }
      }
    }
  }

  private func line(_ name: LocalizedStringKey, _ value: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 20) {
      Text(name).frame(width: 140, alignment: .leading)
      Text(verbatim: value)
    }
  }

  private var video: String {
    guard let source = controller.preparation?.video, source.effectiveHeight > 0 else { return "-" }
    let size = source.width > 0 ? "\(source.width)x\(source.effectiveHeight)" : "\(source.effectiveHeight)p"
    return [
      "\(size)\(source.fps > 0 ? " \(source.fps) fps" : "")",
      source.codec ?? "",
      source.bitrate.flatMap(Self.bitrate) ?? "",
    ].filter { !$0.isEmpty }.joined(separator: "  ")
  }

  private var audio: String {
    guard let source = controller.preparation?.audio else { return "-" }
    let parts = [source.codec ?? "", source.bitrate.flatMap(Self.bitrate) ?? ""].filter { !$0.isEmpty }
    return parts.isEmpty ? "-" : parts.joined(separator: "  ")
  }

  private static func bitrate(_ reported: Int) -> String? {
    guard let bits = LiveProviderHLSVariants.bits(reported) else { return nil }
    return bits >= 1_000_000 ? String(format: "%.1f Mbps", Double(bits) / 1_000_000) : "\(Int((Double(bits) / 1_000).rounded())) kbps"
  }

  private static func bufferedAhead(_ player: AVPlayer) -> TimeInterval {
    let now = player.currentTime()
    guard let range = player.currentItem?.loadedTimeRanges.map(\.timeRangeValue).first(where: { $0.containsTime(now) })
    else { return 0 }
    return max(range.end.seconds - now.seconds, 0)
  }
}
