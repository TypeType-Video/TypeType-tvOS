import Foundation

// The part of a playlist the queue has not loaded yet.
struct LivePlaybackQueueSource {
  let next: @MainActor () async throws -> LivePlaybackQueuePage
}

struct LivePlaybackQueuePage {
  let videos: [LiveVideoItem]
  let more: LivePlaybackQueueSource?
}

// Asks for one page at a time, a few videos before the end of the queue.
@MainActor
final class LivePlaybackQueuePager {
  static let prefetchRemaining = 10

  private var source: LivePlaybackQueueSource?
  private var task: Task<Void, Never>?

  func reset(_ source: LivePlaybackQueueSource? = nil) {
    task?.cancel()
    task = nil
    self.source = source
  }

  func follow(_ queue: LivePlaybackQueueSnapshot, append: @escaping @MainActor ([LiveVideoItem]) -> Void) {
    guard let source else { return }
    guard queue.isActive else { return reset() }
    guard task == nil, queue.videos.count - 1 - queue.currentIndex < Self.prefetchRemaining else { return }
    task = Task { [weak self] in
      let page = try? await source.next()
      guard !Task.isCancelled, let self else { return }
      task = nil
      guard let page else { return }
      self.source = page.more
      append(page.videos)
    }
  }
}
