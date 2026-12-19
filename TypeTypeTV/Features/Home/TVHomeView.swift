import SwiftUI

struct TVHomeView: View {
  @StateObject private var model: LiveShelfHomeViewModel
  @StateObject private var preview: LivePreviewPlayer
  let refresh: Int
  let previewsAllowed: Bool
  private let deArrow: LiveDeArrowStore
  private let hidden: LiveHiddenVideos
  private let services: LiveServiceSelection
  let onOpen: (LiveVideoItem) -> Void
  let onPlay: (LiveVideoItem) -> Void
  @State private var refreshing = false
  @State private var loadedServices: [Int] = []

  init(
    dependencies: AppDependencies,
    refresh: Int,
    previewsAllowed: Bool,
    onOpen: @escaping (LiveVideoItem) -> Void,
    onPlay: @escaping (LiveVideoItem) -> Void
  ) {
    self.refresh = refresh
    self.previewsAllowed = previewsAllowed
    _preview = StateObject(wrappedValue: LivePreviewPlayer(service: dependencies.playbackService))
    _model = StateObject(
      wrappedValue: LiveShelfHomeViewModel(
        loader: LiveShelfHomeLoader(
          homeFeed: dependencies.homeFeedService,
          history: dependencies.historyService,
          subscriptions: dependencies.subscriptionsService,
          search: dependencies.searchService,
          library: dependencies.libraryService,
          notifications: dependencies.notificationsService,
          settings: dependencies.settingsService,
          deArrow: dependencies.deArrowStore,
          contentControls: dependencies.contentControlsService,
          services: dependencies.serviceSelection
        )
      )
    )
    deArrow = dependencies.deArrowStore
    hidden = dependencies.hiddenVideos
    services = dependencies.serviceSelection
    self.onOpen = onOpen
    self.onPlay = onPlay
  }

  var body: some View {
    Group {
      switch model.state {
      case .loading:
        TVHomeSkeleton()
      case let .failed(message):
        TVScreenFailure(message: message) { Task { await reload() } }
      case let .loaded(home) where home.featured.isEmpty:
        TVHomeEmpty(services: services) { Task { await reload() } }
      case let .loaded(home):
        TVHomeLoaded(home: home, services: services, hidden: hidden, preview: preview, previewsAllowed: previewsAllowed, refreshing: refreshing,
                     onRefresh: refreshHome, onOpen: onOpen, onPlay: onPlay)
      }
    }
    .tvContentEdges()
    .background(TVPalette.ink.ignoresSafeArea())
    .task {
      guard case .loading = model.state else { return }
      await reload()
    }
    .onChange(of: refresh) { _, _ in Task { await reload() } }
    .onReceive(services.changes.receive(on: DispatchQueue.main)) { _ in
      if services.homeServices.map(\.id) != loadedServices { Task { await reload() } }
    }
    .onReceive(NotificationCenter.default.publisher(for: .liveSettingsDidChange)) { _ in
      deArrow.invalidatePreferences()
      Task { await reload() }
    }
  }

  private func reload() async {
    loadedServices = services.homeServices.map(\.id)
    let saved = hidden.confirmedIDs(in: .continueWatching)
    await model.reload()
    if case .loaded = model.state { hidden.forget(saved, in: .continueWatching) }
  }

  private func refreshHome() {
    refreshing = true
    Task {
      await reload()
      refreshing = false
    }
  }
}

private struct TVHomeEmpty: View {
  let services: LiveServiceSelection
  let onRetry: () -> Void

  var body: some View {
    VStack(spacing: 40) {
      TVEmptyPane(systemImage: "play.rectangle.on.rectangle", title: "Nothing here yet", detail: "The services Home shows have no video right now.")
      HStack(spacing: 24) {
        Button("Try again", action: onRetry).buttonStyle(.tvPillEmphasized)
        TVHomeServicesMenu(selection: services)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
  }
}

struct TVScreenFailure: View {
  let message: String
  let onRetry: () -> Void

  var body: some View {
    VStack(spacing: 32) {
      LiveReactionView(kind: .error, height: 220)
      Text(verbatim: message)
        .font(TVType.body)
        .foregroundStyle(TVPalette.textMid)
        .multilineTextAlignment(.center)
        .frame(maxWidth: 1000)
      Button("Try again", action: onRetry)
        .buttonStyle(.tvPillEmphasized)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
