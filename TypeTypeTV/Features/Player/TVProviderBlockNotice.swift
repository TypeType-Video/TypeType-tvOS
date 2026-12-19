import SwiftUI

struct TVProviderBlockNotice: View {
  let notice: LiveProviderBlockNotice

  var body: some View {
    VStack(spacing: 12) {
      Text(verbatim: notice.title).font(TVType.title).foregroundStyle(TVPalette.textHigh)
      Text(verbatim: notice.detail).font(TVType.body).foregroundStyle(TVPalette.textMid)
      if let countdown = notice.countdown {
        Text("Next try in \(Text(timerInterval: countdown, countsDown: true))")
          .font(TVType.body)
          .monospacedDigit()
          .foregroundStyle(TVPalette.textMid)
      }
    }
    .multilineTextAlignment(.center)
    .padding(.horizontal, 56)
    .padding(.vertical, 36)
    .background(TVPalette.surface.opacity(0.92), in: RoundedRectangle(cornerRadius: TVDimens.panelRadius))
    .frame(maxWidth: 1200)
    .allowsHitTesting(false)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("tv.player.blocked")
  }
}
