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

  let service: LiveSubscriptionsServiceProtocol
  let settingsService: LiveSettingsServiceProtocol?
  let watchProgress: LiveWatchProgressStore?
  private var nextPage: String?
  private var loadTask: Task<Void, Never>?
  private var progressObservation: AnyCancellable?

  init(
    service: LiveSubscriptionsServiceProtocol,
    settingsService: LiveSettingsServiceProtocol? = nil,
    watchProgress: LiveWatchProgressStore? = nil
  ) {
    self.service = service
    self.settingsService = settingsService
    self.watchProgress = watchProgress
    progressObservation = watchProgress?.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
  }

  deinit {
    loadTask?.cancel()
  }

  var canLoadMore: Bool {
    nextPage?.isEmpty == false
  }

  var visibleVideos: [LiveVideoItem] {
    shown(videos)
  }

  var filterLabel: String {
    switch filter {
    case .all:
      return "All subscriptions"
    case .ungrouped:
      return "Ungrouped"
    case .shorts:
      return "Shorts"
    case let .group(_, name):
      return name
    }
  }

  func prepare() async {
    guard state == .idle else { return }
    await reload()
  }

  func reload() async {
    loadTask?.cancel()
    state = .loading
    do {
      async let channelRequest = service.subscriptions()
      async let groupRequest = service.groups()
      async let membershipRequest = service.memberships()
      async let feedRequest = service.feed(
        nextPage: nil,
        filter: filter
      )
      let (loadedChannels, loadedGroups, loadedMemberships, page) = try await (
        channelRequest,
        groupRequest,
        membershipRequest,
        feedRequest
      )
      try Task.checkCancellation()
      await refreshWatchedSettings()
      channels = loadedChannels
      groups = loadedGroups
      memberships = loadedMemberships
      videos = uniqueVisible(page.videos)
      nextPage = page.nextPage
      autoLoadPaused = false
      state = .loaded
      await watchProgress?.load(videos)
    } catch is CancellationError {
      return
    } catch {
      state = .failed(message(for: error))
    }
  }

  func loadMore() async {
    guard !isLoadingMore, let nextPage, !nextPage.isEmpty else {
      return
    }
    isLoadingMore = true
    defer { isLoadingMore = false }
    do {
      let page = try await service.feed(
        nextPage: nextPage,
        filter: filter
      )
      let existing = Set(videos.map(\.canonicalID))
      let shownBefore = visibleVideos.count
      let added = uniqueVisible(page.videos).filter { !existing.contains($0.canonicalID) }
      videos.append(contentsOf: added)
      self.nextPage = page.nextPage
      await watchProgress?.load(added)
      pauseIfNothingShowed(since: shownBefore)
    } catch is CancellationError {
      return
    } catch let error as NetworkError {
      if case .statusCode(409, _, _) = error {
        await reload()
        return
      }
      state = .failed(message(for: error))
    } catch {
      state = .failed(message(for: error))
    }
  }

  func selectFilter(_ newFilter: LiveSubscriptionFilter) async {
    guard filter != newFilter else { return }
    filter = newFilter
    loadTask?.cancel()
    state = .loading
    do {
      let page = try await service.feed(nextPage: nil, filter: filter)
      videos = uniqueVisible(page.videos)
      nextPage = page.nextPage
      autoLoadPaused = false
      state = .loaded
      await watchProgress?.load(videos)
    } catch is CancellationError {
      return
    } catch {
      state = .failed(message(for: error))
    }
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

  private func uniqueVisible(
    _ candidates: [LiveVideoItem]
  ) -> [LiveVideoItem] {
    var seen: Set<String> = []
    return candidates.filter {
      seen.insert($0.canonicalID).inserted
    }
  }

  func normalizedChannelURL(_ value: String) -> String {
    value.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
      .lowercased()
  }

  func message(for error: Error) -> String {
    (error as? LocalizedError)?.errorDescription
      ?? "Subscriptions could not be loaded."
  }
}
