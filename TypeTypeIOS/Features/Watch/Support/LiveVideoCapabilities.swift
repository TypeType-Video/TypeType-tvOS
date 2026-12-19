import AVFoundation
import TypeTypePlayerKit
import UIKit

// What this device can show above 1080p, and what it has proven unable to.
final class LiveVideoCapabilities: @unchecked Sendable {
  struct Display: Equatable {
    var height = 0
    var showsHDR = false
  }

  let throughput = LiveThroughput()
  private let decodesVP9: @Sendable () -> Bool
  private let automaticGoesAbove1080p: Bool
  private let lock = NSLock()
  private var display: Display
  private var isRefused = false
  private var heavyTier: Int?

  init(
    display: Display = Display(),
    automaticGoesAbove1080p: Bool = false,
    decodesVP9: @escaping @Sendable () -> Bool = { VideoDecoderSupport.decodesVP9 }
  ) {
    self.display = display
    self.automaticGoesAbove1080p = automaticGoesAbove1080p
    self.decodesVP9 = decodesVP9
  }

  @MainActor
  func refreshDisplay() {
    let bounds = UIScreen.main.nativeBounds
#if os(tvOS)
    let showsHDR = LiveDisplayMode.showsHDR
#else
    let showsHDR = AVPlayer.eligibleForHDRPlayback
#endif
    let current = Display(height: Int(min(bounds.width, bounds.height)), showsHDR: showsHDR)
    lock.withLock { display = current }
  }

  func highResolutionSources(in sources: [LivePlaybackVideoSource]) -> [LivePlaybackVideoSource] {
    let candidates = sources.filter(\.isHighResolution)
    guard !candidates.isEmpty, !lock.withLock({ isRefused }), decodesVP9() else { return [] }
    let showsHDR = lock.withLock { display.showsHDR }
    let byTier = Dictionary(grouping: candidates.filter { showsHDR || !$0.isHDR }, by: \.tier)
    return byTier.values.flatMap { versions in
      let hdr = versions.filter(\.isHDR)
      return hdr.isEmpty ? versions : hdr
    }
  }

  // The automatic choice stays at what the screen can show and the connection has been carrying.
  func suitsAutomaticChoice(_ source: LivePlaybackVideoSource) -> Bool {
    guard source.isHighResolution else { return true }
    guard automaticGoesAbove1080p else { return false }
    let (height, heavy) = lock.withLock { (display.height, heavyTier) }
    return source.tier <= height
      && heavy.map { source.tier < $0 } ?? true
      && throughput.carries(source.bitrate)
  }

  func noteRefusal() {
    lock.withLock { isRefused = true }
  }

  func noteTooHeavy(_ tier: Int) {
    lock.withLock { heavyTier = min(heavyTier ?? tier, tier) }
  }
}
