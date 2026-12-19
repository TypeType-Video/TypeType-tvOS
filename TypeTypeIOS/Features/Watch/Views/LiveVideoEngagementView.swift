import SwiftUI

struct LiveVideoEngagementView: View {
  let likeCount: Int64
  let dislikeCount: Int64
  let subscriberCount: Int64?
  let onChannel: (() -> Void)?
  let video: LiveVideoItem
  @StateObject var viewModel: LiveVideoEngagementViewModel
  @Environment(\.liveWatchExtrasEnabled) private var extrasEnabled
  @Environment(\.dynamicTypeSize) var dynamicTypeSize

  init(
    video: LiveVideoItem,
    stream: LivePlaybackStream?,
    allowsSubscription: Bool,
    service: LiveSubscriptionsServiceProtocol,
    subscriberCount: Int64? = nil,
    onChannel: (() -> Void)? = nil
  ) {
    self.video = video
    likeCount = stream?.likeCount ?? -1
    dislikeCount = stream?.dislikeCount ?? -1
    self.subscriberCount = subscriberCount
    self.onChannel = onChannel
    _viewModel = StateObject(
      wrappedValue: LiveVideoEngagementViewModel(
        video: video,
        allowsSubscription: allowsSubscription,
        service: service
      )
    )
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      statsRow

      channelBanner

      if let message = viewModel.message {
        Text(message)
          .font(.caption)
          .foregroundStyle(.secondary)
          .transition(.opacity)
      }
    }
    .task(id: extrasEnabled) {
      guard extrasEnabled else { return }
      await viewModel.prepare()
    }
    .accessibilityIdentifier("live.video.engagement")
  }

  private var statsRow: some View {
    HStack(spacing: 8) {
      if video.viewCount >= 0 {
        metric(count: video.viewCount, symbol: "eye.fill")
          .liveGlassChip()
      }
      if likeCount > 0 {
        metric(count: likeCount, symbol: "hand.thumbsup.fill")
          .liveGlassChip()
      }
      if dislikeCount > 0 {
        metric(count: dislikeCount, symbol: "hand.thumbsdown.fill")
          .liveGlassChip()
      }
      Spacer(minLength: 0)
    }
    .accessibilityIdentifier("live.video.stats")
  }

  private func metric(
    count: Int64,
    symbol: String
  ) -> some View {
    let formatted = LiveVideoMetadataFormatter.compactCount(count)
    return Label {
      Text(formatted)
        .foregroundStyle(.primary)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    } icon: {
      Image(systemName: symbol)
        .foregroundStyle(.secondary)
    }
    .font(.subheadline)
  }
}
