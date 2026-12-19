import Foundation

extension AppDependencies {
  @MainActor
  static func live(
    platform: LivePlatformServices,
    crashReports: LiveCrashReportArchive
  ) -> AppDependencies {
    let serverStore = ServerStore()
    LiveImageURLResolver.baseURLProvider = {
      serverStore.selectedServer()?.baseURL
    }
    let sessionStore = SessionStore(
      keychain: SecureKeychainService()
    )
#if DEBUG
    if CommandLine.arguments.contains("--typetype-reset-live-state") {
      sessionStore.clearAllSessions()
      LiveDownloadCenter.resetPersistentState()
      LiveDiagnosticsStore.resetPersistentState()
      UserDefaults.standard.removeObject(
        forKey: AppConfig.serverListKey
      )
      UserDefaults.standard.removeObject(
        forKey: AppConfig.selectedServerIDKey
      )
      UserDefaults.standard.removeObject(
        forKey: AppConfig.playbackQueueRegistryKey
      )
    }
#endif
    let diagnosticsStore = LiveDiagnosticsStore()
    let client = URLSessionAPIClient(
      serverURLProvider: {
        serverStore.selectedServer()?.baseURL
      },
      accessTokenProvider: {
        guard let serverID = serverStore.selectedServerID() else {
          return nil
        }
        return sessionStore.accessToken(forServerID: serverID)
      },
      diagnosticsStore: diagnosticsStore,
      diagnosticScopeProvider: {
        guard let serverID = serverStore.selectedServerID(),
          let session = sessionStore.session(forServerID: serverID)
        else {
          return nil
        }
        return LiveDiagnosticScope(
          serverID: serverID,
          accountID: session.userID
        )
      }
    )
    let authService = AuthService(
      apiClient: client,
      refreshTokenProvider: {
        serverStore.selectedServerID().flatMap { sessionStore.refreshToken(forServerID: $0) }
      }
    )
    let accountProfileService = LiveAccountProfileService(apiClient: client)
    client.setRefreshCookieObserver { token in
      guard let serverID = serverStore.selectedServerID() else { return }
      sessionStore.setRefreshToken(token, forServerID: serverID)
    }
    client.setTokenRefreshHandler { _ in
      let serverID = serverStore.selectedServerID()
      let token: String
      do {
        token = try await authService.refresh()
      } catch let NetworkError.statusCode(code, message, _) where code == 401 {
        if let serverID {
          NotificationCenter.default.post(
            name: .liveSessionExpired,
            object: nil,
            userInfo: [LiveSessionExpiry.serverIDKey: serverID]
          )
        }
        throw NetworkError.statusCode(code, message)
      }
      guard let serverID,
        sessionStore.updateAccessToken(token, forServerID: serverID)
      else {
        return nil
      }
      return token
    }
    let settingsService = LiveSettingsService(apiClient: client)
    let notificationsService = LiveNotificationsService(apiClient: client)
    let pushNotificationsService = LivePushNotificationsService(
      apiClient: client
    )
    let rssFeedService = LiveRssFeedService(apiClient: client)
    let deArrowService = LiveDeArrowService(
      apiClient: client,
      baseURLProvider: {
        serverStore.selectedServer()?.baseURL
      }
    )
    let imagePipeline = TypeTypeImagePipeline()
    let videoCapabilities = LiveVideoCapabilities()
    return AppDependencies(
      serverStore: serverStore,
      sessionStore: sessionStore,
      serverProbeService: ServerProbeService(),
      authService: authService,
      oidcService: OIDCService(apiClient: client),
      deviceLoginService: LiveDeviceLoginService(apiClient: client),
      resetPasswordService: ResetPasswordService(apiClient: client),
      homeFeedService: HomeFeedService(apiClient: client),
      recommenderFeedbackService: LiveRecommenderFeedbackService(apiClient: client),
      commentsService: LiveCommentsService(apiClient: client),
      downloaderService: LiveDownloaderService(apiClient: client),
      deArrowStore: LiveDeArrowStore(
        service: deArrowService,
        settingsService: settingsService
      ),
      searchService: LiveSearchService(apiClient: client),
      searchHistoryService: LiveSearchHistoryService(apiClient: client),
      channelService: LiveChannelService(apiClient: client),
      subscriptionsService: LiveSubscriptionsService(
        apiClient: client
      ),
      historyService: LiveHistoryService(apiClient: client),
      hiddenPlaceService: LiveHiddenPlaceService(apiClient: client),
      libraryService: LiveLibraryService(apiClient: client),
      dislikesService: LiveDislikesService(apiClient: client),
      libraryLayoutService: LiveLibraryLayoutService(apiClient: client),
      playlistsService: LivePlaylistsService(apiClient: client),
      profileService: LiveProfileService(apiClient: client),
      accountProfileService: accountProfileService,
      settingsService: settingsService,
      serviceSelection: LiveServiceSelection(
        settingsService: settingsService,
        catalog: LiveServerServicesService(apiClient: client),
        loadIcon: { await imagePipeline.image(for: $0, maxPixelSize: 160) }
      ),
      accountPluginsService: LiveAccountPluginsService(apiClient: client),
      notificationsService: notificationsService,
      pushNotificationsService: pushNotificationsService,
      rssFeedService: rssFeedService,
      notificationCenter: LiveNotificationCenter(
        service: notificationsService,
        alerts: platform.notificationPoster.map { poster in
          LiveNotificationAlerts(service: notificationsService, poster: poster, scope: {
            guard let serverID = serverStore.selectedServerID(),
              let session = sessionStore.session(forServerID: serverID),
              !session.userID.hasPrefix("guest:")
            else { return nil }
            return "\(serverID):\(session.userID)"
          })
        }
      ),
      sessionActivityService: LiveSessionActivityService(
        apiClient: client,
        canReport: {
          guard let serverID = serverStore.selectedServerID(),
            let session = sessionStore.session(forServerID: serverID)
          else {
            return false
          }
          return !session.userID.hasPrefix("guest:")
        }
      ),
      adminService: LiveAdminService(apiClient: client),
      adminAccessService: LiveAdminAccessService(apiClient: client),
      contentControlsService: LiveContentControlsService(apiClient: client),
      bugReportsService: LiveBugReportsService(
        apiClient: client,
        diagnosticsStore: diagnosticsStore,
        diagnosticScopeProvider: {
          guard let serverID = serverStore.selectedServerID(),
            let session = sessionStore.session(forServerID: serverID)
          else {
            return nil
          }
          return LiveDiagnosticScope(
            serverID: serverID,
            accountID: session.userID
          )
        }
      ),
      diagnosticsStore: diagnosticsStore,
      importService: LiveImportService(apiClient: client),
      portabilityService: LivePortabilityService(apiClient: client),
      versionService: LiveVersionService(apiClient: client),
      youtubeSessionService: LiveYouTubeSessionService(apiClient: client),
      deviceLinkService: LiveDeviceLinkService(apiClient: client),
      liveChatService: LiveChatService(transport: URLSessionLiveChatTransport(client: client)),
      linkedAccountsService: LiveLinkedAccountsService(apiClient: client),
      twitchService: LiveTwitchService(apiClient: client),
      twitchAccountService: LiveTwitchAccountService(apiClient: client),
      twitchChatService: LiveTwitchChatService(transport: URLSessionLiveChatTransport(client: client)),
      remoteService: LiveRemoteService(apiClient: client),
      remoteStreams: LiveRemoteStreams(transport: URLSessionLiveChatTransport(client: client)),
      focusService: LiveFocusService(apiClient: client),
      recommenderService: LiveRecommenderService(apiClient: client),
      serverStatus: LiveServerStatusMonitor(service: LiveServerEventsService(transport: URLSessionLiveChatTransport(client: client))),
      presenceService: LivePresenceService(apiClient: client),
      shortLinkService: LiveShortLinkService(apiClient: client),
      adminExtrasService: LiveAdminExtrasService(apiClient: client),
      allowedChannelsService: LiveAllowedChannelsService(apiClient: client),
      playbackService: LivePlaybackService(
        apiClient: client,
        serverURLProvider: {
          serverStore.selectedServer()?.baseURL
        },
        videoCapabilities: videoCapabilities
      ),
      videoCapabilities: videoCapabilities,
      imagePipeline: imagePipeline,
      platform: platform,
      crashReports: crashReports
    )
  }
}
