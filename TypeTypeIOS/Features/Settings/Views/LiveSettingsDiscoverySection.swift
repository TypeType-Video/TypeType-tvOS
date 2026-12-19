import SwiftUI

struct LiveSettingsDiscoverySection: View {
  @Binding var settings: LiveSettings
  @EnvironmentObject private var watchProgress: LiveWatchProgressStore
  let services: [VideoService]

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
      LiveSettingToggle(
        "Hide comments and danmaku",
        help: "Stops loading comments and bullet comments.",
        isOn: $settings.hideComments
      )
      if settings.hideSubscriptionLiveStreams != nil {
        LiveSettingToggle(
          "Hide subscription live streams",
          help: "Removes live and upcoming streams from your subscriptions.",
          isOn: Binding(
            get: { settings.hideSubscriptionLiveStreams ?? false },
            set: { settings.hideSubscriptionLiveStreams = $0 }
          )
        )
      }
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
      if settings.hideMembersOnlyContent != nil {
        LiveSettingToggle(
          "Hide members-only videos",
          help: "Removes videos reserved for channel members.",
          isOn: Binding(
            get: { settings.hideMembersOnlyContent ?? false },
            set: { settings.hideMembersOnlyContent = $0 }
          )
        )
      }
      if settings.hideEndScreens != nil {
        LiveSettingToggle(
          "Hide end screens",
          help: "The cards YouTube creators place over the last seconds of a video.",
          isOn: Binding(
            get: { settings.hideEndScreens ?? false },
            set: { settings.hideEndScreens = $0 }
          )
        )
      }
    } header: {
      Text("Hidden sections").liveSectionHeader()
    }
    LiveSection {
      LiveSettingToggle(
        "Enable DeArrow",
        help: "Community-written titles and representative thumbnails for YouTube videos.",
        isOn: $settings.deArrowEnabled
      )
      LiveOptionMenu(
        "Titles",
        selection: $settings.deArrowTitleMode,
        options: [("dearrow", "DeArrow"), ("original", "Original")],
        help: "The title shown for YouTube videos.",
        disabledReason: deArrowReason
      )
      LiveOptionMenu(
        "Thumbnails",
        selection: $settings.deArrowThumbnailMode,
        options: [
          ("dearrow_or_random", "DeArrow or random"),
          ("dearrow", "DeArrow"),
          ("random", "Random"),
          ("original", "Original"),
        ],
        help: "The image shown for YouTube videos.",
        disabledReason: deArrowReason
      )
      LiveOptionMenu(
        "Trust",
        selection: $settings.deArrowTrustMode,
        options: [("accepted", "Accepted"), ("locked", "Locked entries only")],
        help: "Which community entries are used.",
        disabledReason: deArrowReason
      )
    } header: {
      Text("DeArrow").liveSectionHeader()
    }
  }

  private var deArrowReason: LocalizedStringKey? {
    settings.deArrowEnabled ? nil : "Turn on DeArrow to use this."
  }
}
