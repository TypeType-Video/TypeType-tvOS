import Foundation

extension LiveHomeViewModel {
  private static let preparingAttempts = 6

  // The stand-in videos ignore what the account likes: they show only when its own page never comes.
  func waitForPreparedPage(standIn: HomeRecommendationsPage) {
    let request = requestID
    let retry = preparingRetry
    showPreparation()
    preparingTask = Task { [weak self] in
      for _ in 0..<Self.preparingAttempts {
        guard (try? await Task.sleep(for: retry)) != nil else { return }
        guard let self, requestID == request else { return }
        let page = try? await recommendationsPage()
        guard requestID == request, !Task.isCancelled else { return }
        if let page, !page.isPreparing, !page.items.isEmpty { return applyInitial(page) }
      }
      guard let self else { return }
      if standIn.items.isEmpty {
        await showTrending(instead: nil, request: request)
      } else {
        applyInitial(standIn)
      }
    }
  }
}
