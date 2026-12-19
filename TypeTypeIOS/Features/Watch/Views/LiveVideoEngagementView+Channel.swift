import SwiftUI

extension LiveVideoEngagementView {
  var channelBanner: some View {
    let large = dynamicTypeSize.isAccessibilitySize
    let layout = large
      ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
      : AnyLayout(HStackLayout(spacing: 12))
    return Button(action: { onChannel?() }) {
      layout {
        channelIdentity
        if !large { Spacer(minLength: 12) }
        subscribeButton
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
      .padding(12)
      .liveGlassCard(cornerRadius: 14)
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("live.video.channel.banner")
  }

  private var channelIdentity: some View {
    HStack(spacing: 12) {
      LiveRemoteImage(url: video.uploaderAvatar)
        .frame(width: 44, height: 44)
        .clipShape(Circle())
      VStack(alignment: .leading, spacing: 2) {
        HStack(spacing: 4) {
          if video.uploaderName.isEmpty {
            TypeTypeSkeleton(cornerRadius: 5).frame(width: 140, height: 16)
          } else {
            Text(video.uploaderName)
              .font(.headline)
              .foregroundStyle(.primary)
          }
          if video.uploaderVerified {
            Image(systemName: "checkmark.seal.fill")
              .font(.caption)
              .foregroundStyle(.blue)
              .accessibilityLabel("Verified")
          }
        }
        if let subscriberCount, subscriberCount > 0 {
          Text(LiveVideoMetadataFormatter.subscribers(subscriberCount))
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("live.video.channel.subscribers")
        }
      }
    }
  }

  @ViewBuilder private var subscribeButton: some View {
    if viewModel.canSubscribe {
      if viewModel.isChanging {
        ProgressView()
          .controlSize(.small)
          .frame(width: 44, height: 34)
      } else if viewModel.isSubscribed {
        Menu {
          Button("Unsubscribe", systemImage: "person.badge.minus", role: .destructive) {
            Task { await viewModel.toggleSubscription() }
          }
        } label: {
          HStack(spacing: 6) {
            Image(systemName: "checkmark")
            Image(systemName: "chevron.down")
              .font(.caption.weight(.bold))
          }
          .font(.body.weight(.semibold))
          .foregroundStyle(.primary)
          .padding(.horizontal, 14)
          .frame(height: 34)
          .background(.quaternary, in: Capsule())
        }
        .disabled(viewModel.isLoading)
        .accessibilityLabel(Text("Subscribed"))
        .accessibilityIdentifier("live.video.subscribe")
      } else {
        Button("Subscribe") {
          Task { await viewModel.toggleSubscription() }
        }
        .buttonStyle(LiveChipButtonStyle(isFilled: true, isActive: true))
        .disabled(viewModel.isLoading)
        .accessibilityIdentifier("live.video.subscribe")
      }
    }
  }
}
