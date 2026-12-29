import SwiftUI

struct TVShellView: View {
  @ObservedObject var coordinator: RootCoordinator
  @State var tab = TVTab.home
  @State var paths = TVTabPaths()
  @State private var subscriptionsReset = 0
  @State var playing: TVPlayback?
  @State var playbackEnded = 0
  @State var menuRequest: TVVideoMenuRequest?
  @State var screensaver = false
  @State var remoteSearch = TVRemoteSearchRequest()
  @StateObject var remote = TVRemoteReceiver()
  @State private var contentScrolled = false
  @State private var librarySection = TVLibrarySection.history
  @State private var landed = false
  @AppStorage(TVDeviceSetting.backReturnsKey) private var backReturns = false
  @State var contentFocus: [TVTab: Int] = [:]
  @StateObject private var account: TVAccountSettings
  @Environment(\.scenePhase) private var scenePhase

  init(coordinator: RootCoordinator) {
    self.coordinator = coordinator
    _account = StateObject(wrappedValue: TVAccountSettings(service: coordinator.dependencies.settingsService))
  }

  var body: some View {
    Group {
      if landed { tabs } else { TVPalette.ink.ignoresSafeArea() }
    }
    .task {
      await withTaskGroup(of: Void.self) { group in
        group.addTask { await account.load() }
        group.addTask { _ = try? await Task.sleep(for: .seconds(2)) }
        await group.next()
        land()
        await group.waitForAll()
      }
    }
  }

  private var tabs: some View {
    TabView(selection: $tab) {
      NavigationStack(path: $paths.home) {
        TVHomeView(
          dependencies: coordinator.dependencies,
          refresh: playbackEnded,
          previewsAllowed: tab == .home && paths.home.isEmpty && playing == nil,
          onOpen: { open($0) },
          onPlay: { playing = TVPlayback($0) }
        )
        .navigationDestination(for: TVRoute.self, destination: destination)
      }
      .environment(\.tvContentFocusRequest, contentFocus[.home] ?? 0)
      .tabItem { Label("Home", systemImage: "house") }
      .tag(TVTab.home)

      NavigationStack(path: $paths.subscriptions) {
        TVSubscriptionsView(dependencies: coordinator.dependencies, reset: subscriptionsReset, onOpen: { open($0) },
                            onOpenChannel: { openChannel($0) })
          .navigationDestination(for: TVRoute.self, destination: destination)
      }
      .environment(\.tvContentFocusRequest, contentFocus[.subscriptions] ?? 0)
      .tabItem { Label("Subscriptions", systemImage: "play.square.stack") }
      .tag(TVTab.subscriptions)

      twitchTab

      NavigationStack(path: $paths.search) {
        TVSearchView(
          dependencies: coordinator.dependencies,
          onOpen: { open($0) },
          onOpenChannel: { openChannel($0.url) },
          onOpenPlaylist: { push(.playlist($0)) }
        )
        .navigationDestination(for: TVRoute.self, destination: destination)
      }
      .environment(\.tvContentFocusRequest, contentFocus[.search] ?? 0)
      .environment(\.tvRemoteSearch, remoteSearch)
      .tabItem { Image(systemName: "magnifyingglass").accessibilityLabel(Text("Search")) }
      .tag(TVTab.search)

      NavigationStack(path: $paths.library) {
        TVLibraryView(dependencies: coordinator.dependencies, refresh: playbackEnded, section: $librarySection, onOpen: { open($0) }, onPlay: { play($0) })
          .navigationDestination(for: TVRoute.self, destination: destination)
      }
      .environment(\.tvContentFocusRequest, contentFocus[.library] ?? 0)
      .tabItem { Label("Library", systemImage: "square.stack") }
      .tag(TVTab.library)

      TVSettingsView(coordinator: coordinator)
        .environment(\.tvContentFocusRequest, contentFocus[.settings] ?? 0)
        .tabItem { Image(systemName: "gearshape").accessibilityLabel(Text("Settings")) }
        .tag(TVTab.settings)
    }
    .environmentObject(account)
    .environment(\.tvRemote, remote)
    // Closed here on purpose: suspended with an open link, the app would still be listed as a TV that answers.
    .task(id: scenePhase == .background) {
      guard scenePhase != .background else { return }
      await remote.run(dependencies: coordinator.dependencies, handle: handleRemote)
    }
    .onChange(of: remoteScreen, initial: true) { _, screen in remote.screen = screen }
    .environment(\.tvVideoMenu) { menuRequest = $0 }
    .environment(\.tvVideoMenuShown, menuRequest != nil)
    .disabled(menuRequest != nil)
    .environment(\.tvContentScrolled) { scrolled in if contentScrolled != scrolled { contentScrolled = scrolled } }
    .onChange(of: tab) { _, _ in contentScrolled = false }
    .modifier(TVShellJournal(tab: tab, depths: paths.depths, playing: playing?.video.canonicalID, menu: menuRequest?.video.canonicalID))
    .background(TVTabReselect(menuReturns: backReturns, onReselect: returnToRoot) {
      TVJournal.note("tabs", "menu on bar returns focus to \(tab) content")
      contentFocus[tab, default: 0] += 1
    })
    .overlay { TVTopBarMarks(user: coordinator.currentUser, hidden: contentScrolled) }
    .overlay {
      if let request = menuRequest {
        TVVideoMenuPanel(
          request: request, dependencies: coordinator.dependencies,
          onPlay: { menuRequest = nil; playing = TVPlayback(request.video) },
          onOpenChannel: { menuRequest = nil; openChannel(request.video.uploaderURL) },
          onClose: { menuRequest = nil }
        )
        .transition(.move(edge: .trailing).combined(with: .opacity))
      }
    }
    .animation(.easeOut(duration: 0.26), value: menuRequest?.video.canonicalID)
    .background(TVPalette.ink.ignoresSafeArea())
    .environment(\.liveReactions, coordinator.dependencies.reactions)
    .environment(\.tvServices, coordinator.dependencies.serviceSelection)
    .modifier(TVScreensaverHost(
      allowed: playing == nil && menuRequest == nil, showing: $screensaver, homeFeed: coordinator.dependencies.homeFeedService
    ))
    .environment(\.livePrewarm) { video in
      coordinator.dependencies.playbackPrewarmer?.prewarm(video)
    }
    .modifier(TVServerStatusOverlay(monitor: coordinator.dependencies.serverStatus, runs: true))
    .onChange(of: account.settings) { _, settings in
      guard let settings else { return }
      coordinator.dependencies.playbackCoordinator.applySettings(settings)
      coordinator.dependencies.watchProgress.thresholdPercent = settings.watchedThresholdPercent ?? 0
    }
    .fullScreenCover(item: $playing) { request in
      TVPlayerScreen(video: request.video, start: request.start, playback: coordinator.dependencies.playbackCoordinator, dependencies: coordinator.dependencies,
                     onOpenChannel: { url in Task { openChannel(url) } },
                     onOpenPlaylist: { playlist in Task { push(.playlist(playlist)) } }) {
        playing = nil
        playbackEnded += 1
      }
      .modifier(TVServerStatusOverlay(monitor: coordinator.dependencies.serverStatus))
      .environment(\.tvRemote, remote)
      .environment(\.tvServices, coordinator.dependencies.serviceSelection)
    }
  }

  private func land() {
    guard !landed else { return }
    defer { landed = true }
    let page = account.landingPage
    AppLogger.app.notice("landing \(page ?? "unknown", privacy: .public)")
    switch page {
    case "subscriptions": return tab = .subscriptions
    case "history": librarySection = .history
    case "favorites": librarySection = .favorites
    case "watch-later": librarySection = .watchLater
    case "playlists": break
    default: return
    }
    tab = .library
  }

  func open(_ video: LiveVideoItem) { push(.detail(video)) }

  func openChannel(_ url: String) {
    if case let .channel(login)? = URL(string: url).flatMap(LiveTwitchLink.target(for:)) {
      return push(.twitch(.channel(login)))
    }
    push(.channel(url))
  }

  func push(_ route: TVRoute) { paths.push(route, on: tab) }

  private func returnToRoot() {
    TVJournal.note("tabs", "reselect \(tab), stack empty \(paths.isEmpty(tab))")
    if paths.isEmpty(tab) {
      if tab == .subscriptions { subscriptionsReset += 1 }
    } else {
      paths.popToRoot(tab)
    }
  }
}
