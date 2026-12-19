import SwiftUI

// A burst when the channel changes, or all the time without a signal.
struct LiveTelevisionSnow: View {
  let turn: Int
  let lasts: Bool
  let isStill: Bool
  @State private var frame: Int?

  private struct Burst: Hashable {
    let turn: Int
    let lasts: Bool
    let isStill: Bool
  }

  var body: some View {
    ZStack {
      if let frame, Self.frames.indices.contains(frame) {
        Image(decorative: Self.frames[frame], scale: 1).interpolation(.none).resizable()
      }
    }
    .task(id: Burst(turn: lasts ? 0 : turn, lasts: lasts, isStill: isStill)) { await play() }
  }

  private func play() async {
    guard !isStill else {
      frame = lasts ? 0 : nil
      return
    }
    var left = lasts ? Int.max : turn == 0 ? 0 : 3
    while left > 0 {
      left -= 1
      frame = ((frame ?? -1) + 1) % max(Self.frames.count, 1)
      guard (try? await Task.sleep(for: .milliseconds(60))) != nil else { return }
    }
    frame = nil
  }

  private static let frames: [CGImage] = (0..<4).compactMap { _ in
    let width = 64
    let height = 72
    let pixels = Data((0..<width * height).map { _ in UInt8.random(in: 0..<210) })
    guard let provider = CGDataProvider(data: pixels as CFData) else { return nil }
    return CGImage(
      width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width,
      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGBitmapInfo(rawValue: 0),
      provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
    )
  }
}
