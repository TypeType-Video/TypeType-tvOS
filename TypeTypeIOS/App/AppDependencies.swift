import Foundation

final class AppDependencies {
  let serverStore: ServerStore
  let sessionStore: SessionStore
  let serverProbeService: ServerProbeServiceProtocol
  let authService: AuthServiceProtocol
  let oidcService: OIDCServiceProtocol
  let deviceLoginService: LiveDeviceLoginServiceProtocol?
  let resetPasswordService: ResetPasswordServiceProtocol
  let homeFeedService: HomeFeedServiceProtocol
  let recommenderFeedbackService: LiveRecommenderFeedbackServiceProtocol?
  let commentsService: LiveCommentsServiceProtocol
  let downloaderService: LiveDownloaderServiceProtocol
  let deArrowStore: LiveDeArrowStore
  let searchService: LiveSearchServiceProtocol
  let searchHistoryService: LiveSearchHistoryServiceProtocol
  let channelService: LiveChannelServiceProtocol
  let subscriptionsService: LiveSubscriptionsServiceProtocol
  let historyService: LiveHistoryServiceProtocol
  let hiddenPlaceService: LiveHiddenPlaceServiceProtocol?
  let libraryService: LiveLibraryServiceProtocol
  let dislikesService: LiveDislikesServiceProtocol?
  let libraryLayoutService: LiveLibraryLayoutServiceProtocol?
  let playlistsService: LivePlaylistsServiceProtocol
  let profileService: LiveProfileServiceProtocol
  let accountProfileService: LiveAccountProfileServiceProtocol?
  let settingsService: LiveSettingsServiceProtocol
  let serviceSelection: LiveServiceSelection
  let accountPluginsService: LiveAccountPluginsServiceProtocol?
  let notificationsService: LiveNotificationsServiceProtocol
  let pushNotificationsService: LivePushNotificationsServiceProtocol?
  let rssFeedService: LiveRssFeedServiceProtocol?
  let notificationCenter: LiveNotificationCenter
  lazy var notificationPermissionManager: LiveNotificationPermissionManaging =
    LiveNotificationPermissionService()
  var pushNotificationsEnabled = false
  var rssEnabled = false
  var twitchEnabled = false
  var recommenderEnabled = false
  var aiLabelsEnabled = false
  let sessionActivityService: LiveSessionActivityServiceProtocol
  let adminService: LiveAdminServiceProtocol
  let adminAccessService: LiveAdminAccessServiceProtocol
  let contentControlsService: LiveContentControlsServiceProtocol
  let bugReportsService: LiveBugReportsServiceProtocol
  let diagnosticsStore: LiveDiagnosticsStore
  let importService: LiveImportServiceProtocol
  let portabilityService: LivePortabilityServiceProtocol
  let versionService: LiveVersionServiceProtocol
  let youtubeSessionService: LiveYouTubeSessionServiceProtocol?
  let deviceLinkService: LiveDeviceLinkServiceProtocol?
  let liveChatService: LiveChatService?
  let linkedAccountsService: LiveLinkedAccountsServiceProtocol?
  let twitchService: LiveTwitchServiceProtocol?
  let twitchAccountService: LiveTwitchAccountServiceProtocol?
  let twitchChatService: LiveTwitchChatService?
  let remoteService: LiveRemoteServiceProtocol?
  let remoteStreams: LiveRemoteStreams?
  let focusService: LiveFocusServiceProtocol?
  let recommenderService: LiveRecommenderServiceProtocol?
  let serverStatus: LiveServerStatusMonitor?
  let presenceService: LivePresenceServiceProtocol?
  let shortLinkService: LiveShortLinkServiceProtocol?
  let adminExtrasService: LiveAdminExtrasServiceProtocol?
  let allowedChannelsService: LiveAllowedChannelsServiceProtocol?
  let playbackService: LivePlaybackServiceProtocol?
  let videoCapabilities: LiveVideoCapabilities
  let watchProgress: LiveWatchProgressStore
  let imagePipeline: TypeTypeImagePipeline
  let platform: LivePlatformServices
  let crashReports: LiveCrashReportArchive
  lazy var connectivityMonitor = LiveConnectivityMonitor()
  @MainActor
  lazy var downloadCenter: LiveDownloadCenter = {
    LiveDownloadCenter(
      service: downloaderService,
      scopeProvider: { [weak self] in
        guard let self,
          let serverID = serverStore.selectedServerID(),
          let session = sessionStore.session(forServerID: serverID)
        else {
          return nil
        }
        return LiveDownloadScope(
          serverID: serverID,
          accountID: session.userID
        )
      }
    )
  }()
  @MainActor
  lazy var appPreferences = LiveAppPreferencesStore()
  @MainActor lazy var startQuality = LiveStartQuality(preferences: appPreferences, connectivity: connectivityMonitor)
  @MainActor lazy var toasts = LiveToastCenter()
  @MainActor lazy var accountPlugins = LiveAccountPluginsModel(service: accountPluginsService)
  @MainActor lazy var reactions = LiveReactionPicker()
  @MainActor lazy var hiddenVideos = LiveHiddenVideos()
  @MainActor lazy var videoReactions = LiveVideoReactions(library: libraryService, dislikes: dislikesService)
  @MainActor lazy var videoHider = LiveVideoHider(service: hiddenPlaceService, hidden: hiddenVideos)
  @MainActor
  lazy var playbackPrewarmer: LivePlaybackPrewarmer? = playbackService.map {
    LivePlaybackPrewarmer(
      service: $0,
      settingsService: settingsService,
      historyService: historyService,
      appPreferences: appPreferences,
      videoCapabilities: videoCapabilities,
      startQuality: startQuality
    )
  }
  @MainActor
  lazy var playbackCoordinator: LivePlaybackCoordinator = {
    let coordinator = LivePlaybackCoordinator(
      settingsService: settingsService,
      appPreferences: appPreferences,
      scopeProvider: { [weak self] in
        guard let self,
          let serverID = serverStore.selectedServerID(),
          let session = sessionStore.session(forServerID: serverID)
        else {
          return nil
        }
        return LivePlaybackScope(
          serverID: serverID,
          accountID: session.userID
        )
      },
      playerFactory: { [unowned self] video, autoplay in
        LivePlayerController(
          video: video,
          dependencies: self,
          autoplay: autoplay
        )
      }
    )
    coordinator.prewarmer = playbackPrewarmer
    playbackPrewarmer?.currentVideoURL = { [weak coordinator] in coordinator?.currentVideo?.url }
    coordinator.hiddenVideos = hiddenVideos
    return coordinator
  }()

  @MainActor
  init(
    serverStore: ServerStore,
    sessionStore: SessionStore,
    serverProbeService: ServerProbeServiceProtocol,
    authService: AuthServiceProtocol,
    oidcService: OIDCServiceProtocol,
    deviceLoginService: LiveDeviceLoginServiceProtocol? = nil,
    resetPasswordService: ResetPasswordServiceProtocol,
    homeFeedService: HomeFeedServiceProtocol,
    recommenderFeedbackService: LiveRecommenderFeedbackServiceProtocol? = nil,
    commentsService: LiveCommentsServiceProtocol,
    downloaderService: LiveDownloaderServiceProtocol,
    deArrowStore: LiveDeArrowStore,
    searchService: LiveSearchServiceProtocol,
    searchHistoryService: LiveSearchHistoryServiceProtocol,
    channelService: LiveChannelServiceProtocol,
    subscriptionsService: LiveSubscriptionsServiceProtocol,
    historyService: LiveHistoryServiceProtocol,
    hiddenPlaceService: LiveHiddenPlaceServiceProtocol? = nil,
    libraryService: LiveLibraryServiceProtocol,
    dislikesService: LiveDislikesServiceProtocol? = nil,
    libraryLayoutService: LiveLibraryLayoutServiceProtocol? = nil,
    playlistsService: LivePlaylistsServiceProtocol,
    profileService: LiveProfileServiceProtocol,
    accountProfileService: LiveAccountProfileServiceProtocol? = nil,
    settingsService: LiveSettingsServiceProtocol,
    serviceSelection: LiveServiceSelection,
    accountPluginsService: LiveAccountPluginsServiceProtocol? = nil,
    notificationsService: LiveNotificationsServiceProtocol,
    pushNotificationsService: LivePushNotificationsServiceProtocol? = nil,
    rssFeedService: LiveRssFeedServiceProtocol? = nil,
    notificationCenter: LiveNotificationCenter,
    sessionActivityService: LiveSessionActivityServiceProtocol,
    adminService: LiveAdminServiceProtocol,
    adminAccessService: LiveAdminAccessServiceProtocol,
    contentControlsService: LiveContentControlsServiceProtocol,
    bugReportsService: LiveBugReportsServiceProtocol,
    diagnosticsStore: LiveDiagnosticsStore = LiveDiagnosticsStore(),
    importService: LiveImportServiceProtocol,
    portabilityService: LivePortabilityServiceProtocol = LivePortabilityNoopService(),
    versionService: LiveVersionServiceProtocol = LiveVersionUnavailableService(),
    youtubeSessionService: LiveYouTubeSessionServiceProtocol? = nil,
    deviceLinkService: LiveDeviceLinkServiceProtocol? = nil,
    liveChatService: LiveChatService? = nil,
    linkedAccountsService: LiveLinkedAccountsServiceProtocol? = nil,
    twitchService: LiveTwitchServiceProtocol? = nil,
    twitchAccountService: LiveTwitchAccountServiceProtocol? = nil,
    twitchChatService: LiveTwitchChatService? = nil,
    remoteService: LiveRemoteServiceProtocol? = nil,
    remoteStreams: LiveRemoteStreams? = nil,
    focusService: LiveFocusServiceProtocol? = nil,
    recommenderService: LiveRecommenderServiceProtocol? = nil,
    serverStatus: LiveServerStatusMonitor? = nil,
    presenceService: LivePresenceServiceProtocol? = nil,
    shortLinkService: LiveShortLinkServiceProtocol? = nil,
    adminExtrasService: LiveAdminExtrasServiceProtocol? = nil,
    allowedChannelsService: LiveAllowedChannelsServiceProtocol? = nil,
    playbackService: LivePlaybackServiceProtocol? = nil,
    videoCapabilities: LiveVideoCapabilities = LiveVideoCapabilities(),
    watchProgress: LiveWatchProgressStore = LiveWatchProgressStore(),
    imagePipeline: TypeTypeImagePipeline = TypeTypeImagePipeline(),
    platform: LivePlatformServices,
    crashReports: LiveCrashReportArchive = LiveCrashReportArchive()
  ) {
    self.serverStore = serverStore
    self.sessionStore = sessionStore
    self.serverProbeService = serverProbeService
    self.authService = authService
    self.oidcService = oidcService
    self.deviceLoginService = deviceLoginService
    self.resetPasswordService = resetPasswordService
    self.homeFeedService = homeFeedService
    self.recommenderFeedbackService = recommenderFeedbackService
    self.commentsService = commentsService
    self.downloaderService = downloaderService
    self.deArrowStore = deArrowStore
    self.searchService = searchService
    self.searchHistoryService = searchHistoryService
    self.channelService = channelService
    self.subscriptionsService = subscriptionsService
    self.historyService = historyService
    self.hiddenPlaceService = hiddenPlaceService
    self.libraryService = libraryService
    self.dislikesService = dislikesService
    self.libraryLayoutService = libraryLayoutService
    self.playlistsService = playlistsService
    self.profileService = profileService
    self.accountProfileService = accountProfileService
    self.settingsService = settingsService
    self.serviceSelection = serviceSelection
    self.accountPluginsService = accountPluginsService
    self.notificationsService = notificationsService
    self.pushNotificationsService = pushNotificationsService
    self.rssFeedService = rssFeedService
    self.notificationCenter = notificationCenter
    self.sessionActivityService = sessionActivityService
    self.adminService = adminService
    self.adminAccessService = adminAccessService
    self.contentControlsService = contentControlsService
    self.bugReportsService = bugReportsService
    self.diagnosticsStore = diagnosticsStore
    self.importService = importService
    self.portabilityService = portabilityService
    self.versionService = versionService
    self.youtubeSessionService = youtubeSessionService
    self.deviceLinkService = deviceLinkService
    self.liveChatService = liveChatService
    self.linkedAccountsService = linkedAccountsService
    self.twitchService = twitchService
    self.twitchAccountService = twitchAccountService
    self.twitchChatService = twitchChatService
    self.remoteService = remoteService
    self.remoteStreams = remoteStreams
    self.focusService = focusService
    self.recommenderService = recommenderService
    self.serverStatus = serverStatus
    self.presenceService = presenceService
    self.shortLinkService = shortLinkService
    self.adminExtrasService = adminExtrasService
    self.allowedChannelsService = allowedChannelsService
    self.playbackService = playbackService
    self.videoCapabilities = videoCapabilities
    self.watchProgress = watchProgress
    watchProgress.loader = { [historyService] urls in try await historyService.progress(videoURLs: urls) }
    self.imagePipeline = imagePipeline
    self.platform = platform
    self.crashReports = crashReports
  }
}
