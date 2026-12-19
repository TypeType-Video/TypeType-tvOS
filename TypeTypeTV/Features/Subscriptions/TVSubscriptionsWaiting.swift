import SwiftUI

struct TVSubscriptionsWaiting: View {
  let wait: LiveFeedWait
  let channels: [LiveSubscription]

  var body: some View {
    VStack(spacing: 12) {
      LiveWaitingTelevision(channels: channels, noSignal: wait.held, size: 340) { channel in
        TVRemoteImage(url: URL(string: channel.avatarURL), placeholder: false)
      }
      .tint(TVPalette.accent)
      Text(verbatim: wait.title).font(TVType.title).foregroundStyle(TVPalette.textHigh)
      Text(verbatim: wait.detail).font(TVType.body).foregroundStyle(TVPalette.textMid)
    }
    .multilineTextAlignment(.center)
    .frame(maxWidth: .infinity)
    .padding(.horizontal, TVDimens.safeStart)
    .padding(.top, 40)
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("tv.subscriptions.waiting")
  }
}
