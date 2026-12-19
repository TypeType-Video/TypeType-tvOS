import SwiftUI

struct LiveSubscriptionsWaiting: View {
  let wait: LiveFeedWait
  let channels: [LiveSubscription]
  @ScaledMetric(relativeTo: .title) private var televisionSize = 200.0

  var body: some View {
    GeometryReader { proxy in
      ScrollView {
        VStack(spacing: 8) {
          LiveWaitingTelevision(channels: channels, noSignal: wait.held, size: min(televisionSize, 280)) { channel in
            LiveRemoteImage(url: URL(string: channel.avatarURL))
          }
          Text(verbatim: wait.title)
            .font(.title2.weight(.semibold))
            .accessibilityAddTraits(.isHeader)
          Text(verbatim: wait.detail)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .contentTransition(.numericText())
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 480)
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: proxy.size.height)
      }
    }
    .background(LiveThemeBackground().ignoresSafeArea())
    .accessibilityIdentifier("live.subscriptions.waiting")
  }
}
