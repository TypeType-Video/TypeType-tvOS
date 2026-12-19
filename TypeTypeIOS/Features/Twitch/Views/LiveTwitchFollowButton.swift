import SwiftUI

// One line, never wrapped: the row around it gives way, not the label.
struct LiveTwitchFollowButton: View {
  @ObservedObject var model: LiveTwitchFollowModel
  let login: String
  var onLink: (() -> Void)?
  @Environment(\.liveTwitchAccount) private var account

  var body: some View {
    if let account {
      Group {
        if model.needsRelink {
          link("Link again", systemImage: "exclamationmark.triangle.fill", tint: .orange)
            .accessibilityHint(Text("Twitch no longer accepts the linked account. Link it again in Linked accounts."))
        } else if model.linked == false {
          link("Follow", systemImage: "heart", tint: .purple)
            .accessibilityHint(Text("Link a Twitch account to follow channels."))
        } else if let state = model.state {
          Button { Task { await model.toggle(login: login, account: account) } } label: {
            Label(state.following ? "Following" : "Follow", systemImage: state.following ? "heart.fill" : "heart")
          }
          .buttonStyle(.borderedProminent)
          .tint(state.following ? .secondary : .purple)
          .disabled(model.pending)
          .accessibilityLabel(state.following ? Text("Unfollow") : Text("Follow"))
          .accessibilityAddTraits(state.following ? .isSelected : [])
        } else if model.lookupFailed {
          Button { Task { await model.load(login: login, account: account) } } label: {
            Label("Retry", systemImage: "arrow.clockwise")
          }
          .buttonStyle(.bordered)
          .disabled(model.checking)
          .accessibilityLabel(Text("Follow state unknown"))
          .accessibilityHint(Text("Checks again whether you follow this channel."))
        } else if model.checking {
          Button {} label: { ProgressView() }
            .buttonStyle(.bordered)
            .disabled(true)
            .accessibilityLabel(Text("Checking whether you follow this channel"))
        }
      }
      .controlSize(.small)
      .lineLimit(1)
      .fixedSize()
      .accessibilityIdentifier("live.twitch.follow")
    }
  }

  @ViewBuilder
  private func link(_ title: LocalizedStringKey, systemImage: String, tint: Color) -> some View {
    Group {
      if let onLink {
        Button(action: onLink) { Label(title, systemImage: systemImage) }
      } else {
        NavigationLink(value: LiveTwitchRoute.linkAccount) { Label(title, systemImage: systemImage) }
      }
    }
    .buttonStyle(.borderedProminent)
    .tint(tint)
  }
}

struct LiveTwitchFollowRow: View {
  let login: String
  @ObservedObject var model: LiveTwitchFollowModel
  @ObservedObject var alerts: LiveTwitchLiveAlertsModel
  @Environment(\.liveTwitchAccount) private var account

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 8) {
        LiveTwitchFollowButton(model: model, login: login)
        if model.state?.following == true, let account, let current = alerts.alerts, current.enabled {
          LiveTwitchLiveBell(notifies: current.notifies(login)) {
            Task { await alerts.set(login, notifies: !current.notifies(login), account: account) }
          }
        }
        if let subscription = model.subscription { LiveTwitchSubBadge(subscription: subscription) }
      }
      if model.failed {
        Text("Twitch refused the follow.").font(.caption).foregroundStyle(.red)
      }
    }
    .task(id: model.state?.following) {
      // The bell needs its own lookup when the first one failed along with the follow state.
      if model.state?.following == true, alerts.alerts == nil, let account { await alerts.load(account) }
    }
  }
}

struct LiveTwitchLiveBell: View {
  let notifies: Bool
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Image(systemName: notifies ? "bell.fill" : "bell.slash")
    }
    .buttonStyle(.bordered)
    .controlSize(.small)
    .tint(notifies ? .purple : .secondary)
    .fixedSize()
    .accessibilityLabel(notifies ? Text("Live notifications on") : Text("Live notifications off"))
    .accessibilityHint(notifies ? Text("Stops the notifications when this channel goes live.")
                                : Text("Sends a notification when this channel goes live."))
    .accessibilityIdentifier("live.twitch.live-bell")
  }
}

struct LiveTwitchSubBadge: View {
  let subscription: LiveTwitchSubscription

  var body: some View {
    Label { Text(verbatim: LiveTwitchChatText.subscription(subscription)) } icon: { Image(systemName: "star.fill") }
      .font(.caption.weight(.semibold))
      .foregroundStyle(.purple)
      .lineLimit(1)
      .fixedSize()
      .padding(.horizontal, 10)
      .padding(.vertical, 5)
      .background(Color.purple.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text(verbatim: ([LiveTwitchChatText.subscription(subscription)] + LiveTwitchChatText.subscriptionDetails(subscription)).joined(separator: ", ")))
  }
}
