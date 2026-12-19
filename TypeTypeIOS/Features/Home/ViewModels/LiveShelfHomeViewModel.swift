import Combine
import Foundation

@MainActor
final class LiveShelfHomeViewModel: ObservableObject {
  enum State: Equatable {
    case loading
    case loaded(LiveShelfHome)
    case failed(String)
  }

  @Published private(set) var state = State.loading
  private let load: () async throws -> LiveShelfHome
  private let recommendationsAreReady: () async -> Bool
  private let preparingRetry: Duration
  private(set) var preparingTask: Task<Void, Never>?
  private var generation = 0

  init(
    recommendationsAreReady: @escaping () async -> Bool = { true },
    preparingRetry: Duration = .seconds(10),
    load: @escaping () async throws -> LiveShelfHome
  ) {
    self.recommendationsAreReady = recommendationsAreReady
    self.preparingRetry = preparingRetry
    self.load = load
  }

  convenience init(loader: LiveShelfHomeLoader) {
    self.init(recommendationsAreReady: loader.recommendationsAreReady, load: loader.load)
  }

  func loadIfNeeded() async {
    guard case .loading = state else { return }
    await reload()
  }

  func reload() async {
    preparingTask?.cancel()
    generation += 1
    let current = generation
    if case .failed = state { state = .loading }
    do {
      let home = try await load()
      guard current == generation else { return }
      state = .loaded(home)
      if home.isPreparing { followPreparation(current) }
    } catch is CancellationError {
      return
    } catch {
      guard current == generation else { return }
      state = .failed(LiveHomeViewModel.message(for: error))
    }
  }

  private func followPreparation(_ current: Int) {
    let retry = preparingRetry
    preparingTask = Task { [weak self] in
      for _ in 0..<Self.preparingAttempts {
        guard (try? await Task.sleep(for: retry)) != nil, let self, current == generation else { return }
        guard await recommendationsAreReady(), current == generation, !Task.isCancelled else { continue }
        if let home = try? await load(), current == generation, !Task.isCancelled { state = .loaded(home) }
        return
      }
      guard let self, current == generation, case let .loaded(home) = state else { return }
      state = .loaded(LiveShelfHome(featured: home.featured, shelves: home.shelves.filter { !$0.videos.isEmpty }))
    }
  }

  private static let preparingAttempts = 6
}
