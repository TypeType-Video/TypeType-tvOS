import SwiftUI

struct LiveTwitchChannelHeader: View {
  let channel: LiveTwitchChannel
  let follow: LiveTwitchFollowModel
  let alerts: LiveTwitchLiveAlertsModel

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 14) {
        LiveTwitchAvatar(url: channel.user.avatarURL, size: 72)
        VStack(alignment: .leading, spacing: 4) {
          Text(verbatim: channel.user.name)
            .font(.title2.weight(.bold))
            .accessibilityAddTraits(.isHeader)
          Text("\(LiveTwitchFormat.count(channel.followers)) followers")
            .font(.subheadline)
            .foregroundStyle(.secondary)
          if channel.live == nil {
            Text("Offline")
              .font(.caption.weight(.semibold))
              .foregroundStyle(.secondary)
          }
        }
      }
      LiveTwitchFollowRow(login: channel.user.login, model: follow, alerts: alerts)
      if !channel.description.isEmpty {
        Text(verbatim: channel.description)
          .font(.subheadline)
          .foregroundStyle(.secondary)
      }
    }
  }
}

struct LiveTwitchChannelLive: View {
  let stream: LiveTwitchStream
  @Environment(\.liveTwitchPlay) private var play

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Button { play(LiveTwitchPlayback.item(live: stream)) } label: {
        LiveTwitchStreamCard(stream: stream)
      }
      .buttonStyle(.plain)
      if let started = LiveTwitchFormat.date(stream.startedAt) {
        Text("Live for \(started, style: .relative)")
          .font(.caption)
          .foregroundStyle(.secondary)
      }
      if !stream.tags.isEmpty {
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 8) {
            ForEach(stream.tags, id: \.self) { tag in
              NavigationLink(value: LiveTwitchRoute.tag(tag)) {
                Text(verbatim: tag)
                  .font(.caption.weight(.semibold))
                  .padding(.horizontal, 10)
                  .padding(.vertical, 5)
                  .background(.quaternary, in: Capsule())
              }
              .buttonStyle(.plain)
              .accessibilityLabel(Text("See the lives tagged \(tag)"))
            }
          }
        }
      }
    }
  }
}
