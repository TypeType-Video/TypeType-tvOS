import Foundation

// The highest quality the measured connection carries, with the same table as the other TypeType apps.
enum LiveAutomaticQuality {
  private static let needed: [(height: Int, bitsPerSecond: Double)] = [
    (2_160, 25_000_000), (1_440, 13_000_000), (1_080, 6_500_000), (720, 3_500_000), (480, 1_800_000),
  ]
  static let lowest = 360

  // Nil when nothing was measured: nothing known means nothing against the best quality.
  static func limit(for bitsPerSecond: Double?) -> Int? {
    guard let bitsPerSecond, bitsPerSecond > 0 else { return nil }
    return needed.first { bitsPerSecond >= $0.bitsPerSecond }?.height ?? lowest
  }

  // After stalls, only a connection measured too slow for the quality lowers it: a pause of the server does not.
  static func lowered(from height: Int, latest bitsPerSecond: Double?) -> Int? {
    guard height > lowest, let limit = limit(for: bitsPerSecond), limit < height else { return nil }
    return limit
  }
}
