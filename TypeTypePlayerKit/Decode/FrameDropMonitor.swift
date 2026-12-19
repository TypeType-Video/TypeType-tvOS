// Judges the latest frames only: one hiccup is forgiven, a decoder that cannot keep up is not.
struct FrameDropMonitor {
  private(set) var shown = 0
  private(set) var dropped = 0
  private(set) var failed = 0
  private var recent: [Bool] = []
  private var failuresInARow = 0

  mutating func noteShown() {
    shown += 1
    failuresInARow = 0
    note(dropped: false)
  }

  mutating func noteLate() {
    dropped += 1
    failuresInARow = 0
    note(dropped: true)
  }

  mutating func noteFailed() {
    failed += 1
    failuresInARow += 1
    note(dropped: true)
  }

  mutating func startOver() {
    recent.removeAll()
    failuresInARow = 0
  }

  var isBroken: Bool { failuresInARow >= Self.failureLimit }

  var isTooSlow: Bool {
    recent.count >= Self.window && recentDrops * 4 > recent.count
  }

  var recentDrops: Int { recent.filter { $0 }.count }

  private mutating func note(dropped: Bool) {
    recent.append(dropped)
    if recent.count > Self.window { recent.removeFirst() }
  }

  static let window = 120
  static let failureLimit = 8
}
