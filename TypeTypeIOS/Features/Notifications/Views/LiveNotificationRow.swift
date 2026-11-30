import SwiftUI

struct LiveNotificationRow: View {
  let notification: LiveNotification
  @ObservedObject private var deArrowStore: LiveDeArrowStore
  let onOpen: () -> Void

  init(
    notification: LiveNotification,
    deArrowStore: LiveDeArrowStore,
    onOpen: @escaping () -> Void
  ) {
    self.notification = notification
    self.deArrowStore = deArrowStore
    self.onOpen = onOpen
  }

  var body: some View {
    Button(action: onOpen) {
      HStack(alignment: .top, spacing: 12) {
        thumbnail
          .frame(width: 112, height: 63)
          .clipped()
          .clipShape(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
          )
        VStack(alignment: .leading, spacing: 5) {
          Text(kindLabel)
            .font(.caption.weight(.semibold))
            .foregroundStyle(notification.live == nil ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.purple))
            .lineLimit(1)
          Text(branding.title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.primary)
            .lineLimit(2)
          HStack(spacing: 6) {
            if let live = notification.live {
              Image(systemName: "dot.radiowaves.left.and.right").foregroundStyle(.purple)
              Text(verbatim: live.category.isEmpty ? "Twitch" : "Twitch · \(live.category)")
                .lineLimit(1)
            } else {
              LiveRemoteImage(
                url: URL(string: notification.channelAvatarURL)
              )
              .frame(width: 18, height: 18)
              .clipShape(Circle())
              Text(notification.channelName)
                .lineLimit(1)
            }
          }
          .font(.caption)
          .foregroundStyle(.secondary)
          Text(dateLine)
            .font(.caption2)
            .foregroundStyle(.tertiary)
        }
        Spacer(minLength: 0)
      }
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityIdentifier("live.notifications.row")
    .opacity(notification.read ? 0.68 : 1)
    .accessibilityValue(notification.read ? Text("Read") : Text("Unread"))
    .task { await deArrowStore.prepare(notification.video) }
  }

  private var date: Date {
    let value = notification.publishedAt > 10_000_000_000
      ? TimeInterval(notification.publishedAt) / 1_000
      : TimeInterval(notification.publishedAt)
    return Date(timeIntervalSince1970: value)
  }

  private var kindLabel: String {
    if notification.live != nil { return String(localized: "\(notification.channelName) is live") }
    return notification.type == "subscription_new_video" ? String(localized: "New video") : notification.title
  }

  @ViewBuilder
  private var thumbnail: some View {
    if notification.live != nil {
      ZStack {
        Color.purple.opacity(0.14)
        LiveRemoteImage(url: URL(string: notification.channelAvatarURL))
          .frame(width: 44, height: 44)
          .clipShape(Circle())
          .overlay { Circle().stroke(Color.purple, lineWidth: 2) }
      }
    } else {
      LiveRemoteImage(url: branding.thumbnailURL)
        .aspectRatio(16 / 9, contentMode: .fill)
    }
  }

  private var dateLine: String {
    guard date > Date().addingTimeInterval(60) else {
      return date.formatted(.relative(presentation: .named))
    }
    return String(localized: "Scheduled \(date.formatted(date: .abbreviated, time: .shortened))")
  }

  private var branding: LiveVideoBranding {
    deArrowStore.branding(for: notification.video)
  }
}
