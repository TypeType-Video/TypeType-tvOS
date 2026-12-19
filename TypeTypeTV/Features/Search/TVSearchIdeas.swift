import Foundation

@MainActor
final class TVSearchIdeas: ObservableObject {
  @Published private(set) var trending: [LiveVideoItem] = []
  @Published private(set) var suggestions: [String] = []
  private let service: LiveSearchServiceProtocol
  private var trendingService: Int?

  init(service: LiveSearchServiceProtocol) {
    self.service = service
  }

  func loadTrending(serviceID: Int, hidesShorts: Bool) async {
    guard trendingService != serviceID else { return }
    trending = []
    do {
      let videos = try await service.trending(serviceID: serviceID)
      guard !Task.isCancelled else { return }
      trending = LiveHomeViewModel.uniqueVisibleVideos(videos).hidingShorts(hidesShorts)
      trendingService = serviceID
    } catch {
      AppLogger.network.failure("Loading the trending videos", error)
    }
  }

  func suggest(for query: String, serviceID: Int) async {
    let term = query.trimmingCharacters(in: .whitespaces)
    guard !term.isEmpty, !term.contains("://") else { return suggestions = [] }
    guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return }
    do {
      let values = try await service.suggestions(query: term, serviceID: serviceID)
      guard !Task.isCancelled else { return }
      suggestions = values.filter { $0.caseInsensitiveCompare(term) != .orderedSame }.prefix(6).map { $0 }
    } catch {
      if !Task.isCancelled { suggestions = [] }
    }
  }
}
