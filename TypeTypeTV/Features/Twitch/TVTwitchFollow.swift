import SwiftUI

struct TVTwitchFollowButton: View {
  let login: String
  let account: LiveTwitchAccountServiceProtocol
  let onRoute: (TVRoute) -> Void
  @StateObject private var model = LiveTwitchFollowModel()

  var body: some View {
    HStack(spacing: 24) {
      if model.needsRelink {
        Button { onRoute(.twitch(.linkAccount)) } label: { Label("Link again", systemImage: "exclamationmark.triangle.fill") }
          .buttonStyle(.tvPill)
          .accessibilityHint(Text("Twitch no longer accepts the linked account. Link it again in Linked accounts."))
      } else if model.linked == false {
        Button { onRoute(.twitch(.linkAccount)) } label: { Label("Follow", systemImage: "heart") }
          .buttonStyle(.tvPill)
          .accessibilityHint(Text("Link a Twitch account to follow channels."))
      } else if let state = model.state {
        Button { Task { await model.toggle(login: login, account: account) } } label: {
          Label(state.following ? "Following" : "Follow", systemImage: state.following ? "heart.fill" : "heart")
        }
        .buttonStyle(state.following ? .tvPillEmphasized : .tvPill)
        .disabled(model.pending)
        .accessibilityLabel(state.following ? Text("Unfollow") : Text("Follow"))
        if let subscription = state.subscription {
          Label {
            Text(verbatim: ([LiveTwitchChatText.subscription(subscription)] + LiveTwitchChatText.subscriptionDetails(subscription)).joined(separator: " · "))
          } icon: { Image(systemName: "star.fill") }
            .font(TVType.meta)
            .foregroundStyle(TVPalette.accentSoft)
        }
      } else if model.lookupFailed {
        Button { Task { await model.load(login: login, account: account) } } label: { Label("Retry", systemImage: "arrow.clockwise") }
          .buttonStyle(.tvPill)
          .disabled(model.checking)
          .accessibilityLabel(Text("Follow state unknown"))
          .accessibilityHint(Text("Checks again whether you follow this channel."))
      } else if model.checking {
        Button {} label: { ProgressView() }
          .buttonStyle(.tvPill)
          .disabled(true)
          .accessibilityLabel(Text("Checking whether you follow this channel"))
      }
      if model.failed {
        Text("Twitch refused the follow.").font(TVType.meta).foregroundStyle(TVPalette.accentSoft)
      }
    }
    .task(id: login) { await model.load(login: login, account: account) }
  }
}

struct TVTwitchFollowedRows: View {
  let account: LiveTwitchAccountServiceProtocol
  let onPlay: (LiveVideoItem) -> Void
  let onRoute: (TVRoute) -> Void
  @StateObject private var model = LiveTwitchFollowedModel()

  var body: some View {
    VStack(alignment: .leading, spacing: 56) {
      if let failure = model.failure {
        HStack(spacing: 24) {
          TVTwitchRefreshFailure(message: failure)
          Button { Task { await model.load(account) } } label: { Label("Retry", systemImage: "arrow.clockwise") }
            .buttonStyle(.tvPill)
            .accessibilityIdentifier("tv.twitch.followed-retry")
        }
        .focusSection()
        .padding(.horizontal, TVDimens.safeStart)
      }
      if model.needsRelink {
        VStack(alignment: .leading, spacing: 20) {
          Text("Twitch no longer accepts the linked account. Link it again in Linked accounts.")
            .font(TVType.body)
            .foregroundStyle(TVPalette.textMid)
          Button { onRoute(.twitch(.linkAccount)) } label: {
            Label("Link your Twitch account again", systemImage: "exclamationmark.triangle.fill")
          }
          .buttonStyle(.tvPill)
          .accessibilityIdentifier("tv.twitch.relink")
        }
        .padding(.horizontal, TVDimens.safeStart)
      }
      if model.linked == false {
        Button { onRoute(.twitch(.linkAccount)) } label: { Label("Link a Twitch account", systemImage: "person.crop.circle.badge.plus") }
          .buttonStyle(.tvPill)
          .padding(.horizontal, TVDimens.safeStart)
          .accessibilityIdentifier("tv.twitch.link-account")
      }
      if !model.live.isEmpty {
        shelf("Live from channels you follow") {
          ForEach(model.live) { stream in
            TVTwitchStreamCard(stream: stream, width: 440) { onPlay(LiveTwitchPlayback.item(live: stream)) }
          }
        }
      }
      if !model.videos.isEmpty {
        shelf("Past broadcasts from channels you follow") {
          ForEach(model.videos) { video in
            TVTwitchMediaTile(title: video.title, previewURL: video.previewURL, duration: video.lengthSeconds, detail: video.owner.name) {
              onPlay(LiveTwitchPlayback.item(video: video))
            }
          }
        }
      }
      if !model.channels.isEmpty {
        shelf("Channels you follow") {
          ForEach(model.channels, id: \.login) { user in
            Button { onRoute(.twitch(.channel(user.login))) } label: {
              VStack(spacing: 14) {
                TVRemoteImage(url: LiveImageURLResolver.resolve(user.avatarURL))
                  .frame(width: 140, height: 140)
                  .clipShape(Circle())
                Text(verbatim: user.displayName).font(TVType.meta).lineLimit(1).frame(width: 180)
              }
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text(verbatim: user.displayName))
          }
        }
      }
    }
    .task { await model.load(account) }
  }

  private func shelf<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
    VStack(alignment: .leading, spacing: 24) {
      TVTwitchSectionTitle(title: title).padding(.leading, TVDimens.safeStart)
      ScrollView(.horizontal) {
        LazyHStack(alignment: .top, spacing: 40) { content() }
          .padding(.horizontal, TVDimens.safeStart)
          .padding(.vertical, 24)
      }
      .scrollClipDisabled()
    }
  }
}
