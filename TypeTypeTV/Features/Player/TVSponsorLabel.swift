import SwiftUI

struct TVSponsorLabel: View {
  @ObservedObject var controller: LivePlayerController
  let controlsVisible: Bool

  private static let fullVideoSeconds: TimeInterval = 10

  var body: some View {
    TimelineView(.periodic(from: .now, by: 0.5)) { _ in
      if let window = controller.activeSponsorBlockWindow(at: controller.precisePosition), shows(window) {
        HStack(spacing: 16) {
          Circle().fill(TVPalette.accent).frame(width: 18, height: 18)
          title(of: window).font(TVType.title).lineLimit(1)
        }
        .foregroundStyle(TVPalette.textHigh)
        .padding(.horizontal, 28).padding(.vertical, 14)
        .background(TVPalette.ink.opacity(0.72), in: Capsule())
        .transition(.opacity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("tv.player.sponsor-label")
      }
    }
  }

  private func shows(_ window: LiveSponsorBlockWindow) -> Bool {
    guard window.isFullVideo else { return controller.sponsorBlockShowCurrentSegment }
    return controlsVisible || controller.precisePosition < Self.fullVideoSeconds
  }

  private func title(of window: LiveSponsorBlockWindow) -> Text {
    let kind = LiveSponsorBlockPolicy.title(for: window.segment.category)
    return window.isFullVideo ? Text("\(kind) · whole video") : Text(verbatim: kind)
  }
}
