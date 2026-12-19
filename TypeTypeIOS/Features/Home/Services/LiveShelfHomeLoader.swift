import Foundation

// The home of the TV app: a few featured videos above rows from every source, like the Android TV app.
final class LiveShelfHomeLoader {
  struct Sources {
    var recommendations: () async throws -> HomeRecommendationsPage
    var history: () async throws -> [LiveHistoryItem]
    var subscriptionFeed: () async throws -> [LiveVideoItem]
    var trending: (Int) async throws -> [LiveVideoItem]
    var watchLater: () async throws -> [LiveVideoItem]
    var favorites: () async throws -> [LiveVideoItem]
    var shorts: () async throws -> [LiveVideoItem] = { [] }
    // The videos of the unread notifications only: the row disappears once they are read.
    var notifications: () async throws -> [LiveVideoItem] = { [] }
    var settings: () async throws -> LiveSettings = { LiveSettings() }
    // DeArrow's community titles and thumbnails, laid over every video of the home at once.
    var brand: ([LiveVideoItem]) async -> [LiveVideoItem] = { $0 }
    // The account's blocked videos and channels, left out of every row as Android TV's ContentFilter does.
    var blocked: () async throws -> LiveBlockedSets = { LiveBlockedSets() }
    var services: () async -> [VideoService] = { LiveShelfHomeLoader.builtIns }
  }

  static let builtIns = [0, 5, 6].map(VideoService.service)

  private let sources: Sources

  init(sources: Sources) {
    self.sources = sources
  }

  convenience init(
    homeFeed: HomeFeedServiceProtocol,
    history: LiveHistoryServiceProtocol,
    subscriptions: LiveSubscriptionsServiceProtocol,
    search: LiveSearchServiceProtocol,
    library: LiveLibraryServiceProtocol,
    notifications: LiveNotificationsServiceProtocol? = nil,
    settings: LiveSettingsServiceProtocol? = nil,
    deArrow: LiveDeArrowStore? = nil,
    contentControls: LiveContentControlsServiceProtocol? = nil,
    services: LiveServiceSelection? = nil
  ) {
    self.init(
      sources: Sources(
        recommendations: { try await homeFeed.recommendations(serviceID: 0, intent: "auto", limit: 30, cursor: nil) },
        history: { try await history.history(query: nil, from: nil, to: nil, limit: 80, offset: 0) },
        subscriptionFeed: {
          // The other rows do not wait for a first feed that takes long to build.
          try await subscriptions.feed(nextPage: nil, filter: .all) { wait in
            guard let wait, !wait.isLong else { throw CancellationError() }
          }.videos
        },
        trending: { try await search.trending(serviceID: $0) },
        watchLater: { try await library.watchLater().map(\.libraryVideo.video) },
        favorites: { try await library.favorites().map(\.libraryVideo.video) },
        shorts: { try await homeFeed.shorts(limit: 20).items },
        notifications: {
          guard let page = try await notifications?.notifications(page: 1, limit: 20), page.unreadCount > 0 else { return [] }
          return page.items.filter { !$0.read }.map(\.video)
        },
        settings: { try await settings?.settings() ?? LiveSettings() },
        brand: { videos in await deArrow?.branded(videos) ?? videos },
        blocked: {
          guard let contentControls else { return LiveBlockedSets() }
          async let videos = contentControls.items(kind: .blockedVideos)
          async let channels = contentControls.items(kind: .blockedChannels)
          return try await LiveBlockedSets(videos: Set(videos.map(\.url)), channels: Set(channels.map(\.url)))
        },
        services: { await services?.shownOnShelves() ?? Self.builtIns }
      )
    )
  }

  func load() async throws -> LiveShelfHome {
    let sources = sources
    async let services = sources.services()
    async let watched = Self.attempt(sources.history)
    async let feed = Self.attempt(sources.subscriptionFeed)
    async let later = Self.attempt(sources.watchLater)
    async let favorites = Self.attempt(sources.favorites)
    async let unread = Self.attempt(sources.notifications)
    async let settings = Self.attempt(sources.settings)
    async let blockedSets = Self.attempt(sources.blocked)

    let shown = await services
    let showsYouTube = shown.contains { $0.id == 0 }
    async let recommended = showsYouTube ? Self.attempt(sources.recommendations) : nil
    async let shorts = showsYouTube ? Self.attempt(sources.shorts) : nil
    async let trending = Self.trending(shown, sources.trending)

    let recommendedResult = await recommended
    let watchedResult = await watched
    let feedResult = await feed
    let trendingResult = await trending
    let first = shown.first.flatMap { trendingResult[$0.id] }
    let core = [recommendedResult == nil ? first?.error : recommendedResult?.error, first?.error, watchedResult.error, feedResult.error]
    if core.allSatisfy({ $0 != nil }), let first = core.compactMap({ $0 }).first {
      throw first
    }

    // Like Android TV's ContentVisibility: the rows the account turned off are left out.
    let visibility = await settings.value ?? LiveSettings()
    let blocked = await blockedSets.value ?? LiveBlockedSets()
    func allowed(_ videos: [LiveVideoItem]?) -> [LiveVideoItem] { blocked.filter(videos ?? []) }
    let isPreparing = !visibility.hideHomeRecommendations && recommendedResult?.value?.isPreparing == true
    let recommendedVideos = visibility.hideHomeRecommendations || isPreparing ? [] : allowed(recommendedResult?.value?.suggestions)
    let followedVideos = isPreparing ? allowed(feedResult.value).filter { !$0.isShortFormContent } : []
    let trendingVideos = allowed(first?.value)
    let source = [recommendedVideos, followedVideos, trendingVideos].first { !$0.isEmpty } ?? []
    let described = source.filter { !($0.shortDescription ?? "").isEmpty }
    let featured = Array((described.isEmpty ? source : described).prefix(Self.featuredCount))
    let featuredIDs = Set(featured.map(\.canonicalID))
    let inProgress = visibility.hideContinueWatching ? [] : LiveHomeViewModel.inProgress(watchedResult.value ?? [])
      .filter { blocked.allows($0.video) }

    let shelves = [
      Self.shelf("notifications", String(localized: "New from your subscriptions"), allowed(await unread.value)),
      LiveHomeShelf(
        id: "continue",
        title: String(localized: "Continue watching"),
        videos: inProgress.map(\.video),
        progress: Dictionary(inProgress.map { ($0.video.canonicalID, $0.progressFraction) }, uniquingKeysWith: { a, _ in a })
      ),
      Self.shelf("recommended", String(localized: "Recommended for you"), recommendedVideos.filter { !featuredIDs.contains($0.canonicalID) }),
      Self.shelf("subscriptions", String(localized: "From your subscriptions"), allowed(feedResult.value)),
      Self.shelf("trending", String(localized: "Trending now"), showsYouTube ? trendingVideos : []),
      Self.shelf("watch-later", String(localized: "Watch later"), allowed(await later.value)),
      Self.shorts(visibility.hideShorts ? [] : allowed(await shorts?.value)),
    ] + shown.filter { $0.id != 0 }.map {
      Self.shelf("trending-\($0.name.lowercased())", String(localized: "Trending on \($0.name)"), allowed(trendingResult[$0.id]?.value))
    } + [
      Self.shelf("favorites", String(localized: "Liked videos"), allowed(await favorites.value)),
    ]
    let filled = shelves.filter { !$0.videos.isEmpty || ($0.id == "recommended" && isPreparing) }

    let heroes = featured.isEmpty ? Array(filled.first { !$0.videos.isEmpty }?.videos.prefix(1) ?? []) : featured
    let branded = await sources.brand(heroes + filled.flatMap(\.videos))
    let byID = Dictionary(branded.map { ($0.canonicalID, $0) }, uniquingKeysWith: { first, _ in first })
    func brand(_ videos: [LiveVideoItem]) -> [LiveVideoItem] { videos.map { byID[$0.canonicalID] ?? $0 } }
    return LiveShelfHome(
      featured: brand(heroes),
      shelves: filled.map { LiveHomeShelf(id: $0.id, title: $0.title, videos: brand($0.videos), progress: $0.progress) },
      isPreparing: isPreparing
    )
  }

  func recommendationsAreReady() async -> Bool {
    guard let page = try? await sources.recommendations() else { return false }
    return !page.isPreparing && !page.items.isEmpty
  }

  // The one row that keeps short videos: the others leave them out.
  private static func shorts(_ videos: [LiveVideoItem]) -> LiveHomeShelf {
    LiveHomeShelf(id: "shorts", title: String(localized: "Shorts"), videos: Array(LiveHomeViewModel.uniqueVisibleVideos(videos).prefix(shelfLimit)))
  }

  private static func shelf(_ id: String, _ title: String, _ videos: [LiveVideoItem]) -> LiveHomeShelf {
    let visible = LiveHomeViewModel.uniqueVisibleVideos(videos.filter { !$0.isShortFormContent })
    return LiveHomeShelf(id: id, title: title, videos: Array(visible.prefix(shelfLimit)))
  }

  private static func trending(
    _ services: [VideoService], _ load: @escaping (Int) async throws -> [LiveVideoItem]
  ) async -> [Int: Outcome<[LiveVideoItem]>] {
    await withTaskGroup(of: (Int, Outcome<[LiveVideoItem]>).self) { group in
      for id in services.map(\.id) { group.addTask { (id, await attempt { try await load(id) }) } }
      return await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
    }
  }

  private static func attempt<T>(_ work: () async throws -> T) async -> Outcome<T> {
    do {
      return Outcome(value: try await work(), error: nil)
    } catch {
      return Outcome(value: nil, error: error)
    }
  }

  private struct Outcome<T> {
    let value: T?
    let error: Error?
  }

  private static let featuredCount = 4
  private static let shelfLimit = 20
}
