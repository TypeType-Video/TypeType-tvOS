import Foundation

@MainActor
final class LiveTwitchPagedList<Item: Identifiable & Decodable>: ObservableObject where Item.ID: Hashable {
  enum State: Equatable {
    case idle
    case loading
    case loaded
    case failed(String)
  }

  @Published private(set) var state = State.idle
  @Published private(set) var items: [Item] = []
  @Published private(set) var isLoadingMore = false
  @Published private(set) var moreFailed = false

  // Why the items on screen could not be refreshed.
  @Published private(set) var refreshFailure: String?
  @Published private(set) var isReloading = false

  private let load: (String?) async throws -> LiveTwitchPage<Item>
  private var cursor: String?
  private var hasMore = false
  private var generation = 0

  init(load: @escaping (String?) async throws -> LiveTwitchPage<Item>) {
    self.load = load
  }

  var canLoadMore: Bool { hasMore && cursor != nil && state == .loaded && !isReloading }

  func prepare() async {
    guard state == .idle else { return }
    await reload()
  }

  // For another question, such as a new language: the previous answer must not stay on screen.
  func restart() async {
    items = []
    await reload()
  }

  // Pull to refresh cancels its task when the content it refreshes is rebuilt: the request runs in a task of its own,
  // or the list would stay on its spinner for good.
  func reload() async {
    await Task { await performReload() }.value
  }

  private func performReload() async {
    generation += 1
    let current = generation
    isReloading = true
    refreshFailure = nil
    moreFailed = false
    if items.isEmpty { state = .loading }
    do {
      let page = try await load(nil)
      guard current == generation else { return }
      items = Self.unique(page.items, after: [])
      cursor = page.cursor
      hasMore = page.hasMore
      state = .loaded
    } catch {
      guard current == generation else { return }
      let message = LiveTwitchFailure.message(for: error)
      if items.isEmpty { state = .failed(message) } else { refreshFailure = message }
    }
    isReloading = false
  }

  func loadMore() async {
    guard canLoadMore, !isLoadingMore else { return }
    let current = generation
    isLoadingMore = true
    defer { isLoadingMore = false }
    do {
      let page = try await load(cursor)
      guard current == generation else { return }
      items += Self.unique(page.items, after: items)
      cursor = page.cursor
      hasMore = page.hasMore && !page.items.isEmpty
      moreFailed = false
    } catch {
      guard current == generation else { return }
      moreFailed = !(error is CancellationError)
    }
  }

  private static func unique(_ page: [Item], after existing: [Item]) -> [Item] {
    var seen = Set(existing.map(\.id))
    return page.filter { seen.insert($0.id).inserted }
  }
}

enum LiveTwitchFailure {
  static func message(for error: Error) -> String {
    LiveUserError(error).message ?? String(localized: "Twitch could not be loaded right now.")
  }
}
