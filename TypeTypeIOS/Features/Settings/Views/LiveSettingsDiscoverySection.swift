import SwiftUI

struct LiveSettingsDiscoverySection: View {
  @Binding var settings: LiveSettings
  @EnvironmentObject private var watchProgress: LiveWatchProgressStore
  let services: [VideoService]
  var offersAILabels = false

  var body: some View {
    LiveSection {
      LiveOptionMenu(
        "Default landing page",
        selection: $settings.defaultLandingPage,
        options: [
          ("home", "Home", .system("house")),
          ("subscriptions", "Subscriptions", .system("play.square.stack")),
          ("history", "History", .system("clock.arrow.circlepath")),
          ("playlists", "Playlists", .system("music.note.list")),
          ("watch-later", "Watch later", .system("clock")),
          ("favorites", "Liked videos", .system("hand.thumbsup")),
        ],
        help: "The page TypeType opens on after sign-in."
      )
      if services.count > 1 {
        LiveOptionMenu(
          "Default service",
          selection: $settings.defaultService,
          options: services.map { ($0.id, $0.name, .service($0)) },
          help: "Where Home, Search and links open first."
        )
      }
    } header: {
      Text("Opening").liveSectionHeader()
    }
    LiveSection {
      LiveSettingToggle(
        "Hide Continue watching",
        help: "Removes videos in progress from the home page.",
        isOn: $settings.hideContinueWatching
      )
      LiveSettingToggle(
        "Hide home recommendations",
        help: "Removes personalized recommendations from the home page.",
        isOn: $settings.hideHomeRecommendations
      )
      LiveSettingToggle(
        "Hide related videos",
        help: "Removes suggestions from the watch page.",
        isOn: $settings.hideRelatedVideos
      )
      LiveSettingToggle(
        "Hide shorts",
        help: "Removes shorts from search results and related videos.",
        isOn: $settings.hideShorts
      )
      optionalToggle(
        "Hide shorts in search",
        help: "Search results only show longer videos. Shorts stay everywhere else.",
        \.hideSearchShorts,
        disabledReason: settings.hideShorts ? "Shorts are already hidden everywhere." : nil
      )
      if offersAILabels {
        optionalToggle(
          "Hide videos labelled as AI",
          help: "YouTube videos their creator declared altered or synthetic. Only videos someone already opened on this instance are known.",
          \.hideAiLabeledVideos
        )
      }
      LiveSettingToggle(
        "Hide comments and danmaku",
        help: "Stops loading comments and bullet comments.",
        isOn: $settings.hideComments
      )
      optionalToggle("Hide subscription live streams", help: liveStreamsHelp, \.hideSubscriptionLiveStreams)
      optionalToggle(
        "Hide upcoming streams in Subscriptions",
        help: "Removes streams and premieres that have not started yet.",
        \.hideSubscriptionUpcomingStreams
      )
      if settings.hideWatchedSubscriptionVideos != nil {
        LiveSettingToggle(
          "Hide watched videos in Subscriptions",
          help: "Videos you finished leave the Subscriptions feed. The eye button on that page does the same.",
          isOn: Binding(
            get: { settings.hideWatchedSubscriptionVideos ?? false },
            set: { settings.hideWatchedSubscriptionVideos = $0 }
          )
        )
      }
      if settings.watchedThresholdPercent != nil {
        LiveOptionMenu(
          "Counts as watched",
          selection: Binding(
            get: { LiveWatchedRule.thresholds.contains(settings.watchedThresholdPercent ?? 0) ? settings.watchedThresholdPercent ?? 0 : 0 },
            set: { settings.watchedThresholdPercent = $0 }
          ),
          options: LiveWatchedRule.thresholds.map { ($0, $0 == 0 ? "Last minute" : "\($0) %") },
          help: "When a video counts as watched on cards and in Subscriptions."
        )
        .onChange(of: settings.watchedThresholdPercent) { _, value in watchProgress.thresholdPercent = value ?? 0 }
      }
      optionalToggle(
        "Hide members-only videos",
        help: "Removes videos reserved for channel members.",
        \.hideMembersOnlyContent
      )
      optionalToggle(
        "Hide end screens",
        help: "The cards YouTube creators place over the last seconds of a video.",
        \.hideEndScreens
      )
    } header: {
      Text("Hidden sections").liveSectionHeader()
    }
    LiveSettingsDeArrowSection(settings: $settings)
  }

  // A server that does not know a setting leaves it out of its answer: no control is shown for it.
  @ViewBuilder
  private func optionalToggle(
    _ title: LocalizedStringKey,
    help: LocalizedStringKey,
    _ key: WritableKeyPath<LiveSettings, Bool?>,
    disabledReason: LocalizedStringKey? = nil
  ) -> some View {
    if settings[keyPath: key] != nil {
      LiveSettingToggle(
        title,
        help: help,
        isOn: Binding(
          get: { settings[keyPath: key] ?? false },
          set: { settings[keyPath: key] = $0 }
        ),
        disabledReason: disabledReason
      )
    }
  }

  private var liveStreamsHelp: LocalizedStringKey {
    settings.hideSubscriptionUpcomingStreams == nil
      ? "Removes live and upcoming streams from your subscriptions."
      : "Removes live streams from your subscriptions."
  }
}
