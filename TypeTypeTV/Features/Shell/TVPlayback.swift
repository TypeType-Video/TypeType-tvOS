import Foundation

struct TVPlayback: Identifiable, Equatable {
  let video: LiveVideoItem
  let start: TimeInterval?

  var id: String { video.id }

  init(_ video: LiveVideoItem, at start: TimeInterval? = nil) {
    self.video = video
    self.start = start
  }
}
