import Foundation

extension LiveSubscriptionsViewModel {
  struct NewsTiming {
    var whileRefreshing: Duration = .seconds(3)
    var whenSettled: Duration = .seconds(12 * 60)
    var staleAfter: TimeInterval = 60
    var justOpened: TimeInterval = 15
  }

  // Follows the server while the feed is on screen: closely while it reads the channels again, then once in a while.
  func watchForNews() async {
    guard state == .loaded, filter != .shorts else { return }
    if !isRefreshing, Date.now.timeIntervalSince(checkedAt) > newsTiming.staleAfter { await checkForNews() }
    var closeChecks = 0
    while !Task.isCancelled {
      let closely = isRefreshing && closeChecks < 20
      closeChecks += closely ? 1 : 0
      guard (try? await Task.sleep(for: closely ? newsTiming.whileRefreshing : newsTiming.whenSettled)) != nil else { return }
      await checkForNews()
    }
  }

  func checkForNews() async {
    guard state == .loaded, filter != .shorts else { return }
    let request = requestID
    let newest = try? await service.feed(nextPage: nil, filter: filter) { _ in throw CancellationError() }
    guard let newest, request == requestID, state == .loaded else { return }
    checkedAt = .now
    isRefreshing = newest.refreshing
    let found = LiveFeedNews(newest: newest, shown: videos)
    if let found { await watchProgress?.load(found.videos) }
    guard request == requestID else { return }
    news = found
    if isAtTop, Date.now.timeIntervalSince(openedAt) < newsTiming.justOpened { showNews() }
  }

  // Nothing is offered for videos the account would not see in the list.
  var visibleNews: [LiveVideoItem] {
    shown(news?.videos ?? [])
  }
}
