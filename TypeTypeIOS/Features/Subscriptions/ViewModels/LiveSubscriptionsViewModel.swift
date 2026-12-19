import Combine
import Foundation

@MainActor
final class LiveSubscriptionsViewModel: ObservableObject {
  enum Section: String, CaseIterable, Identifiable {
    case videos
    case channels

    var id: String { rawValue }
    var title: String {
      switch self {
      case .videos: String(localized: "Videos")
      case .channels: String(localized: "Channels")
      }
    }
  }

  enum State: Equatable {
    case idle
    case loading
    case loaded
    case failed(String)
  }

  @Published var section = Section.videos
  @Published private(set) var state = State.idle
  @Published private(set) var videos: [LiveVideoItem] = []
  @Published var channels: [LiveSubscription] = []
  @Published private(set) var isLoadingMore = false
  @Published var groups: [LiveSubscriptionGroup] = []
  @Published var memberships: [
    LiveSubscriptionGroupMembership
  ] = []
  @Published var filter = LiveSubscriptionFilter.all
  @Published var isMutatingGroups = false
  @Published var groupActionError: String?
  @Published var hidesWatched: Bool?
  @Published var autoLoadPaused = false
  @Published private(set) var feedWait: LiveFeedWait?
  @Published var news: LiveFeedNews?

  let service: LiveSubscriptionsServiceProtocol
  let settingsService: LiveSettingsServiceProtocol?
  let watchProgress: LiveWatchProgressStore?
  private(set) var nextPage: String?
  private(set) var requestID = UUID()
  private(set) var openedAt = Date.now
  var checkedAt = Date.now
  var isRefreshing = false
  var isAtTop = true
  let newsTiming: NewsTiming
  private var progressObservation: AnyCancellable?

  init(
    service: LiveSubscriptionsServiceProtocol,
    settingsService: LiveSettingsServiceProtocol? = nil,
    watchProgress: LiveWatchProgressStore? = nil,
    newsTiming: NewsTiming = NewsTiming()
  ) {
    self.service = service
    self.newsTiming = newsTiming
    self.settingsService = settingsService
    self.watchProgress = watchProgress
    progressObservation = watchProgress?.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
  }

  var canLoadMore: Bool {
    nextPage?.isEmpty == false
  }

  var isUsable: Bool {
    state == .loaded || feedWait != nil
  }

  var visibleVideos: [LiveVideoItem] {
    shown(videos)
  }

  func prepare() async {
    guard state == .idle else { return }
    await reload()
  }

  func reload() async {
    let request = begin()
    await finish(request) {
      async let firstPage = feed(request)
      try await loadLists(request)
      return try await firstPage
    }
  }

  private func begin() -> UUID {
    let request = UUID()
    requestID = request
    feedWait = nil
    news = nil
    state = .loading
    return request
  }

  private func loadLists(_ request: UUID) async throws {
    async let channelRequest = service.subscriptions()
    async let groupRequest = service.groups()
    async let membershipRequest = service.memberships()
    let lists = try await (channelRequest, groupRequest, membershipRequest)
    await refreshWatchedSettings()
    guard request == requestID else { throw CancellationError() }
    (channels, groups, memberships) = lists
  }

  private func feed(_ request: UUID) async throws -> LiveSubscriptionFeedPage {
    try await service.feed(nextPage: nil, filter: filter) { [weak self] wait in
      guard let self, show(wait, request) else { throw CancellationError() }
    }
  }

  private func show(_ wait: LiveFeedWait?, _ request: UUID) -> Bool {
    guard request == requestID else { return false }
    feedWait = wait.flatMap { $0.isLong ? $0 : nil }
    return true
  }

  private func finish(_ request: UUID, _ load: () async throws -> LiveSubscriptionFeedPage) async {
    do {
      let page = try await load()
      guard request == requestID else { return }
      apply(page)
      isRefreshing = page.refreshing
      openedAt = .now
      checkedAt = .now
      state = .loaded
      feedWait = nil
      await watchProgress?.load(videos)
    } catch {
      guard request == requestID else { return }
      feedWait = nil
      // Left before the end: the next visit asks again, the server went on meanwhile.
      state = error is CancellationError ? .idle : .failed(message(for: error))
    }
  }

  private func apply(_ page: LiveSubscriptionFeedPage) {
    videos = LiveHomeViewModel.uniqueVisibleVideos(page.videos)
    nextPage = page.nextPage
    autoLoadPaused = false
  }

  func showNews() {
    guard let news else { return }
    requestID = UUID()
    self.news = nil
    apply(news.page)
  }

  func loadMore() async {
    guard !isLoadingMore, let nextPage, !nextPage.isEmpty else {
      return
    }
    let request = requestID
    isLoadingMore = true
    defer { isLoadingMore = false }
    do {
      let page = try await service.feed(
        nextPage: nextPage,
        filter: filter
      )
      guard request == requestID else { return }
      let existing = Set(videos.map(\.canonicalID))
      let shownBefore = visibleVideos.count
      let added = LiveHomeViewModel.uniqueVisibleVideos(page.videos).filter { !existing.contains($0.canonicalID) }
      videos.append(contentsOf: added)
      self.nextPage = page.nextPage
      await watchProgress?.load(added)
      pauseIfNothingShowed(since: shownBefore)
    } catch is CancellationError {
      return
    } catch let error as NetworkError {
      guard request == requestID else { return }
      if case .statusCode(409, _, _) = error {
        await reload()
        return
      }
      state = .failed(message(for: error))
    } catch {
      guard request == requestID else { return }
      state = .failed(message(for: error))
    }
  }

  func selectFilter(_ newFilter: LiveSubscriptionFilter) async {
    guard filter != newFilter else { return }
    filter = newFilter
    let request = begin()
    videos = []
    nextPage = nil
    await finish(request) { try await feed(request) }
  }

  func unsubscribe(_ channel: LiveSubscription) async {
    do {
      try await service.unsubscribe(channelURL: channel.channelURL)
      channels.removeAll { $0.id == channel.id }
      await reload()
    } catch {
      state = .failed(message(for: error))
    }
  }

  func message(for error: Error) -> String {
    (error as? LocalizedError)?.errorDescription
      ?? "Subscriptions could not be loaded."
  }
}
