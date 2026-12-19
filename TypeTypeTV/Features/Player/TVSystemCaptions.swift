import AVFoundation
import Combine

@MainActor
final class TVSystemCaptions: NSObject, ObservableObject {
  @Published private(set) var text: String?
  private var output: AVPlayerItemLegibleOutput?
  private weak var item: AVPlayerItem?
  private var observation: AnyCancellable?

  init(player: AVPlayer) {
    super.init()
    observation = player.publisher(for: \.currentItem).receive(on: RunLoop.main).sink { [weak self] item in
      MainActor.assumeIsolated { self?.follow(item) }
    }
  }

  private func follow(_ next: AVPlayerItem?) {
    guard next !== item else { return }
    if let output { item?.remove(output) }
    item = next
    output = nil
    text = nil
    guard let next else { return }
    let output = AVPlayerItemLegibleOutput()
    output.suppressesPlayerRendering = true
    output.setDelegate(self, queue: .main)
    next.add(output)
    self.output = output
  }
}

extension TVSystemCaptions: AVPlayerItemLegibleOutputPushDelegate {
  nonisolated func legibleOutput(
    _ output: AVPlayerItemLegibleOutput, didOutputAttributedStrings strings: [NSAttributedString],
    nativeSampleBuffers nativeSamples: [Any], forItemTime itemTime: CMTime
  ) {
    let lines = strings.map(\.string).filter { !$0.isEmpty }.joined(separator: "\n")
    MainActor.assumeIsolated { text = lines.isEmpty ? nil : lines }
  }

  nonisolated func outputSequenceWasFlushed(_ output: AVPlayerItemOutput) {
    MainActor.assumeIsolated { text = nil }
  }
}
