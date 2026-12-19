import SwiftUI

extension TVPlayerContent {
  var catcher: some View {
    Button(action: select) { Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity) }
      .buttonStyle(TVBareButtonStyle())
      .focused($focus, equals: .catcher)
      .disabled(session.controlsVisible || session.panel != nil || countdownActive || endScreenFocused)
      .onMoveCommand { direction in
        TVJournal.note("player", "move \(direction) on video")
        switch direction {
        case .left: if !session.undoSkip() { session.scrub(direction: -1) }
        case .right: session.scrub(direction: 1)
        case .down: session.showControls(fromBelow: true)
        case .up: if !focusEndScreen() { session.showControls() }
        default: session.showControls()
        }
      }
      .accessibilityLabel(Text(verbatim: controller.video.title))
  }

  var restingFocus: TVPlayerFocus? {
    if countdownActive { return nil }
    if endScreenFocused, let first = endScreenCards.first { return .endScreen(first.id) }
    guard session.controlsVisible else { return .catcher }
    return session.controlsFromBelow ? .play : .seek
  }

  var countdownActive: Bool { playback.autoplayCountdownRemaining != nil }

  var isOpening: Bool {
    controller.position == 0 && (controller.state == .loading || controller.state == .idle)
  }

  var related: [LiveVideoItem] {
    guard !hidesRelated else { return [] }
    return controller.stream?.relatedStreams.filter { !$0.isShortFormContent && !$0.isLive } ?? []
  }

  var hidesRelated: Bool { controller.settings.hideRelatedVideos && !playback.queue.isActive }

  var upcoming: [LiveVideoItem] {
    let queue = playback.queue
    guard queue.isActive else { return related }
    return queue.repeatMode == .all
      ? Array(queue.videos[(queue.currentIndex + 1)...] + queue.videos[..<queue.currentIndex])
      : Array(queue.videos[(queue.currentIndex + 1)...])
  }

  var nextVideo: LiveVideoItem? { upcoming.first }

  func openUpcoming(_ video: LiveVideoItem) {
    if let index = playback.queue.videos.firstIndex(where: { $0.url == video.url }), playback.queue.isActive {
      playback.play(index: index)
    } else {
      playback.open(video)
    }
  }

  private func select() {
    TVJournal.note("player", "select on video")
    if upNextVideo != nil { playback.playUpcomingNow() } else { session.togglePlay() }
  }
}
