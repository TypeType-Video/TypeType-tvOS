import Foundation

extension LivePlaybackCoordinator {
  // Plays a list from `start`, or from its first video. Shuffled, that video still comes first.
  @discardableResult
  func startQueue(
    title: String,
    videos: [LiveVideoItem],
    startingAt start: LiveVideoItem? = nil,
    shuffle: Bool,
    more: LivePlaybackQueueSource? = nil
  ) -> LiveVideoItem? {
    adoptCurrentScopeIfNeeded()
    cancelAutoplayCountdown()
    var seen: Set<String> = []
    let distinct = videos.filter { isPlayable($0) && seen.insert($0.url).inserted }
    var ordered = shuffle ? distinct.shuffled() : distinct
    var index = start.flatMap { start in ordered.firstIndex { $0.url == start.url } } ?? 0
    if shuffle, ordered.indices.contains(index) {
      ordered.swapAt(0, index)
      index = 0
    }
    guard ordered.indices.contains(index) else { return nil }
    let first = ordered[index]
    queuePager.reset(more)
    queue = LivePlaybackQueueSnapshot(
      title: title.trimmingCharacters(in: .whitespacesAndNewlines),
      videos: ordered,
      currentIndex: index,
      repeatMode: .off,
      updatedAt: .now
    )
    persistQueue()
    presentation = .expanded
    replacePlayback(with: first, autoplay: true, opened: true)
    return first
  }

  func followQueue() {
    queuePager.follow(queue) { [weak self] in self?.appendToQueue($0) }
  }

  private func appendToQueue(_ videos: [LiveVideoItem]) {
    guard queue.isActive else { return }
    var seen = Set(queue.videos.map(\.url))
    let added = videos.filter { isPlayable($0) && seen.insert($0.url).inserted }
    guard !added.isEmpty else { return }
    queue.videos.append(contentsOf: added)
    touchAndPersist()
  }
}
