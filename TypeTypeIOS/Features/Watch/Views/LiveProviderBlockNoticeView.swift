import SwiftUI

struct LiveProviderBlockNoticeView: View {
  let notice: LiveProviderBlockNotice

  var body: some View {
    VStack(spacing: 4) {
      Text(verbatim: notice.title).font(.subheadline.weight(.semibold))
      Text(verbatim: notice.detail).font(.footnote).foregroundStyle(.white.opacity(0.85))
      if let countdown = notice.countdown {
        Text("Next try in \(Text(timerInterval: countdown, countsDown: true))")
          .font(.footnote)
          .monospacedDigit()
          .foregroundStyle(.white.opacity(0.85))
      }
    }
    .multilineTextAlignment(.center)
    .foregroundStyle(.white)
    .padding(.horizontal, 14)
    .padding(.vertical, 10)
    .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    .padding(.horizontal, 16)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("live.player.blocked")
  }
}
