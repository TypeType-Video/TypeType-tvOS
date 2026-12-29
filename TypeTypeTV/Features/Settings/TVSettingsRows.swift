import SwiftUI

struct TVSettingsRows: View {
  let group: TVSettingsGroup
  @ObservedObject var model: LiveTVSettingsModel
  @ObservedObject var coordinator: RootCoordinator
  @Binding var picker: TVPickerRequest?
  var rowFocus: FocusState<String?>.Binding
  @AppStorage(TVDeviceSetting.introKey) var intro = "full"
  @AppStorage(TVDeviceSetting.backdropKey) var backdrop = true
  @AppStorage(TVDeviceSetting.videoPreviewsKey) var videoPreviews = true
  @AppStorage(TVDeviceSetting.animatedAvatarKey) var animatedAvatar = true
  @AppStorage(TVDeviceSetting.backReturnsKey) var backReturns = false
  @AppStorage(TVChatLayout.key) var chatLayout = TVChatLayout.over.rawValue
  @AppStorage(TVChatDensity.key) var chatDensity = TVChatDensity.medium.rawValue

  private static let qualities = ["auto", "2160p", "1440p", "1080p", "720p", "480p", "360p"]
  private static let speeds: [Double] = [0.75, 1, 1.25, 1.5, 2]

  private static func seekbarIcons(_ settings: LiveSettings) -> [TVChoice] {
    let hasImage = !(settings.seekbarIconUrl ?? "").isEmpty
    return LiveSeekbarIconChoice.allCases
      .filter { $0 != .custom || hasImage }
      .map { TVChoice(id: $0.rawValue, label: $0.title) }
  }

  private var searchServices: [VideoService] {
    [0, 5, 6].map(VideoService.service) + coordinator.dependencies.serviceSelection.searchServices.filter(\.isPlugin)
  }

  var body: some View {
    switch group {
    case .playback: playback
    case .content:
      content
      if coordinator.dependencies.recommenderEnabled, coordinator.currentUser?.id.hasPrefix("guest:") == false,
        let recommender = coordinator.dependencies.recommenderService {
        TVAlgorithmRows(service: recommender, picker: $picker)
      }
    case .blocked: blocked
    case .performance: performance
    case .screensaver: TVScreensaverRows(picker: $picker, rowFocus: rowFocus)
    case .remote: TVRemoteSettingsRows()
    case .account: account
    case .linked:
      if let youtube = coordinator.dependencies.youtubeSessionService,
        let linked = coordinator.dependencies.linkedAccountsService {
        TVLinkedAccountRows(youtube: youtube, service: linked)
      }
    case .instance: instance
    case .journal: TVJournalRows(service: coordinator.dependencies.bugReportsService)
    case .about:
      TVSettingRow(systemImage: "number", title: "Version", trailing: .value(Bundle.main.version))
      TVSettingRow(systemImage: "face.smiling", title: "Tyme and Piko", trailing: .value(String(localized: "By Situla, MIT license")))
    }
  }

  @ViewBuilder
  private var playback: some View {
    if let settings = model.settings {
      choice("tv", "Default quality", "The quality a video starts in. Auto picks the best your TV can show.",
             Self.qualities.map { TVChoice(id: $0, label: Self.qualityLabel($0)) }, settings.defaultQuality) { value in
        { $0.defaultQuality = value }
      }
      choice("speedometer", "Playback speed", "The speed a video starts at.",
             Self.speeds.map { TVChoice(id: String($0), label: "\($0.formatted())×") }, String(settings.defaultPlaybackSpeed ?? 1)) { value in
        { $0.defaultPlaybackSpeed = Double(value) }
      }
      toggle("forward.end.alt", "Autoplay next video", "Start the next video in the queue after a short countdown.", settings.autoplay) {
        $0.autoplay.toggle()
      }
      toggle("captions.bubble", "Show captions by default", "Turn captions on whenever a video has them.", settings.subtitlesEnabled) {
        $0.subtitlesEnabled.toggle()
      }
      choice("forward", "Sponsor segments", "What to do with sponsored parts of a video.",
             [TVChoice(id: "auto_skip", label: String(localized: "Skip automatically")),
              TVChoice(id: "mark_only", label: String(localized: "Mark only")),
              TVChoice(id: "disabled", label: String(localized: "Off"))], settings.sponsorBlockMode) { value in
        { $0.sponsorBlockMode = value }
      }
      if settings.seekbarIcon != nil {
        choice("tv", "Seekbar icon", "The icon that moves along the progress bar. Your own image is chosen on the phone or on the web.",
               Self.seekbarIcons(settings), LiveSeekbarIconChoice.shown(for: settings).rawValue) { value in
          { $0.seekbarIcon = value }
        }
      }
      toggle("clock.arrow.circlepath", "Save watch history", "Keep a record of what you watch to resume where you left off.",
             !settings.disableWatchHistory) { $0.disableWatchHistory.toggle() }
      chatRows
    } else {
      ProgressView()
    }
  }

  @ViewBuilder
  private var content: some View {
    if let settings = model.settings {
      choice("house", "Start on", "The screen the app opens on.",
             [TVChoice(id: "home", label: String(localized: "Home")),
              TVChoice(id: "subscriptions", label: String(localized: "Subscriptions")),
              TVChoice(id: "history", label: String(localized: "History")),
              TVChoice(id: "favorites", label: String(localized: "Liked videos")),
              TVChoice(id: "watch-later", label: String(localized: "Watch later"))], settings.defaultLandingPage) { value in
        { $0.defaultLandingPage = value }
      }
      TVSettingRow(systemImage: "arrow.uturn.down", title: "Back from the top bar",
                   summary: "Goes back to the screen instead of leaving the app. The TV button still leaves it.",
                   trailing: .toggle(backReturns)) { backReturns.toggle() }
      choice("magnifyingglass", "Search service", "Where a new search looks first.",
             searchServices.map { TVChoice(id: String($0.id), label: $0.name) }, String(settings.defaultService)) { value in
        { $0.defaultService = Int(value) ?? 0 }
      }
      toggle("play.circle", "Continue watching", "The videos you started, at the top of Home.", !settings.hideContinueWatching) {
        $0.hideContinueWatching.toggle()
      }
      toggle("sparkles.tv", "Recommendations", "Suggested videos on Home.", !settings.hideHomeRecommendations) {
        $0.hideHomeRecommendations.toggle()
      }
      if let hidesMusic = settings.hideMusicOnHome {
        toggle("music.note", "Music on the home page",
               "When hidden, music still plays, and stays in search, your subscriptions, your history and your playlists.", !hidesMusic) {
          $0.hideMusicOnHome = !hidesMusic
        }
      }
      toggle("rectangle.stack", "More videos", "Related videos on a video page and in the player.", !settings.hideRelatedVideos) {
        $0.hideRelatedVideos.toggle()
      }
      if let hidesEndScreens = settings.hideEndScreens {
        toggle("rectangle.inset.bottomtrailing.filled", "End screens", "The creator's cards over the last seconds of a YouTube video.", !hidesEndScreens) {
          $0.hideEndScreens = !hidesEndScreens
        }
      }
      toggle("text.bubble", "Comments", "Comments under a video.", !settings.hideComments) { $0.hideComments.toggle() }
      toggle("rectangle.portrait", "Shorts", "Short vertical videos in lists and search.", !settings.hideShorts) {
        $0.hideShorts.toggle()
      }
      if let hidesWatched = settings.hideWatchedSubscriptionVideos {
        toggle("eye", "Watched videos in Subscriptions", "Videos you finished stay in the Subscriptions feed.", !hidesWatched) {
          $0.hideWatchedSubscriptionVideos = !hidesWatched
        }
      }
      if let threshold = settings.watchedThresholdPercent {
        choice("checkmark.circle", "Counts as watched", "When a video counts as watched on cards and in Subscriptions.",
               LiveWatchedRule.thresholds.map { TVChoice(id: String($0), label: $0 == 0 ? String(localized: "Last minute") : "\($0) %") },
               String(LiveWatchedRule.thresholds.contains(threshold) ? threshold : 0)) { value in
          { $0.watchedThresholdPercent = Int(value) ?? 0 }
        }
      }
      if let hidesMembersOnly = settings.hideMembersOnlyContent {
        toggle("person.badge.key", "Members-only videos", "Videos reserved for channel members.", !hidesMembersOnly) {
          $0.hideMembersOnlyContent = !hidesMembersOnly
        }
      }
    } else {
      ProgressView()
    }
  }
}
