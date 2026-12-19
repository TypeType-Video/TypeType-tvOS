import Foundation

struct LiveProviderBlockNotice: Equatable {
  let isRecovering: Bool
  let since: Date
  let retryAt: Date

  init(_ block: LiveProviderBlock, after previous: LiveProviderBlockNotice?, now: Date = Date()) {
    isRecovering = block.isRecovering
    since = previous?.since ?? now
    retryAt = now.addingTimeInterval(block.delay / .seconds(1))
  }

  var title: String { String(localized: "YouTube is blocking this instance") }

  var detail: String {
    if retryAt.timeIntervalSince(since) > 60, isRecovering {
      return String(localized: "This is taking longer than usual. Playback will continue on its own.")
    }
    return isRecovering
      ? String(localized: "It is switching to another connection. Playback will continue on its own.")
      : String(localized: "Playback will continue on its own as soon as YouTube accepts.")
  }

  // Only a long wait is worth a countdown.
  var countdown: ClosedRange<Date>? {
    let start = Date()
    return isRecovering || retryAt <= start ? nil : start...retryAt
  }
}
