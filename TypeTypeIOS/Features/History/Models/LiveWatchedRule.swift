import Foundation

// Must match the other TypeType clients: a chosen threshold of 50 to 100 percent, otherwise the last minute of a long
// video or 90 percent of a short one.
enum LiveWatchedRule {
  static let thresholds = [0, 50, 60, 70, 80, 90, 95, 100]

  static func isWatched(position: TimeInterval, duration: TimeInterval, thresholdPercent: Int) -> Bool {
    guard position.isFinite, duration.isFinite, position > 0, duration > 0 else { return false }
    let bounded = min(position, duration)
    if (50...100).contains(thresholdPercent) { return bounded >= duration * Double(thresholdPercent) / 100 }
    return duration > 60 ? bounded >= duration - 60 : bounded >= duration * 0.9
  }
}
