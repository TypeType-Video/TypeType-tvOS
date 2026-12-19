import SwiftUI

struct LiveTwitchChannelView: View {
  enum Section: Hashable {
    case videos, clips
  }

  let login: String
  @StateObject private var model: LiveTwitchChannelViewModel
  @StateObject private var videos: LiveTwitchPagedList<LiveTwitchVideo>
  @StateObject private var clips: LiveTwitchPagedList<LiveTwitchClip>
  @StateObject private var follow = LiveTwitchFollowModel()
  @StateObject private var alerts = LiveTwitchLiveAlertsModel()
  @State private var section = Section.videos
  @Environment(\.liveTwitchAccount) private var account
  @Environment(\.liveTwitchPlay) private var play

  init(login: String, service: LiveTwitchServiceProtocol) {
    self.login = login
    _model = StateObject(wrappedValue: LiveTwitchChannelViewModel(login: login, service: service))
    _videos = StateObject(wrappedValue: LiveTwitchPagedList { try await service.channelVideos(login: login, after: $0) })
    _clips = StateObject(wrappedValue: LiveTwitchPagedList { try await service.channelClips(login: login, after: $0) })
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 20) {
        switch model.state {
        case .loading:
          ProgressView().frame(maxWidth: .infinity, minHeight: 200)
        case let .failed(message):
          LiveTwitchMessage(text: Text(message), systemImage: "exclamationmark.triangle") {
            Task { await model.load() }
          }
        case .notFound:
          LiveTwitchMessage(text: Text("This channel could not be found."), systemImage: "person.crop.circle.badge.questionmark", retry: nil)
        case let .loaded(channel):
          if let failure = model.refreshFailure { LiveTwitchRefreshFailure(message: failure) }
          LiveTwitchChannelHeader(channel: channel, follow: follow, alerts: alerts)
          if let live = channel.live {
            LiveTwitchChannelLive(stream: live)
          }
          sections
        }
      }
      .padding()
    }
    .background(LiveThemeBackground().ignoresSafeArea())
    .navigationTitle(model.title ?? login)
    .navigationBarTitleDisplayMode(.inline)
    .refreshable { await reload() }
    .task { await model.load() }
    .task { await loadFollow() }
    .accessibilityIdentifier("live.twitch.channel")
  }

  private var sections: some View {
    VStack(alignment: .leading, spacing: 16) {
      Picker("Channel sections", selection: $section) {
        Text("Past broadcasts").tag(Section.videos)
        Text("Clips").tag(Section.clips)
      }
      .pickerStyle(.segmented)
      switch section {
      case .videos:
        LiveTwitchPagedContent(list: videos, empty: "No past broadcasts.", identifier: "live.twitch.videos.more") { items in
          LazyVStack(spacing: 14) {
            ForEach(items) { video in
              LiveTwitchVideoCard(
                title: video.title,
                previewURL: video.previewURL,
                duration: video.lengthSeconds,
                detail: LiveTwitchFormat.videoDetail(views: video.views, created: video.createdAt),
                action: { play(LiveTwitchPlayback.item(video: video)) }
              )
            }
          }
        }
        .task { await videos.prepare() }
      case .clips:
        LiveTwitchPagedContent(list: clips, empty: "No clips.", identifier: "live.twitch.clips.more") { items in
          LazyVStack(spacing: 14) {
            ForEach(items) { clip in
              LiveTwitchVideoCard(
                title: clip.title,
                previewURL: clip.thumbnailURL,
                duration: Int(clip.durationSeconds.rounded()),
                detail: LiveTwitchFormat.videoDetail(views: clip.views, created: clip.createdAt),
                action: { play(LiveTwitchPlayback.item(clip: clip)) }
              )
            }
          }
        }
        .task { await clips.prepare() }
      }
    }
  }

  private func reload() async {
    async let channel: Void = model.load()
    async let following: Void = loadFollow()
    async let list: Void = reloadSection()
    _ = await (channel, following, list)
  }

  private func reloadSection() async {
    switch section {
    case .videos: await videos.reload()
    case .clips: await clips.reload()
    }
  }

  private func loadFollow() async {
    guard let account else { return }
    await follow.load(login: login, account: account)
    await alerts.load(account)
  }
}
