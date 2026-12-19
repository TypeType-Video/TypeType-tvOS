import Foundation

// WebM rounds every time to a millisecond, so a steady 60 fps arrives as 16 and 17 ms steps. Put back on the exact
// grid, frames no longer fall on either side of a screen refresh at random.
struct FrameCadence {
  private let times: [Int64]
  private(set) var frameDuration: Int64?

  init(times: [Int64], timescale: UInt32) {
    let tolerance = Double(timescale) / 1_000 * 1.02
    if times.count >= Self.minimumFrames {
      var best: (spread: Double, unit: Int64, grid: [Int64])?
      for rate in Self.rates {
        let unit = Double(timescale) / rate
        let grid = times.map { Int64((Double($0) / unit).rounded()) }
        let errors = zip(times, grid).map { Double($0) - Double($1) * unit }
        guard errors.allSatisfy({ abs($0) <= tolerance }),
          zip(grid, grid.dropFirst()).allSatisfy({ $0 < $1 })
        else { continue }
        // Over half a second 59.94 and 60 both fit: the right one leaves the steadiest error.
        let spread = Self.spread(errors)
        if spread < (best?.spread ?? .infinity) * 0.99 { best = (spread, Int64(unit.rounded()), grid) }
      }
      if let best {
        frameDuration = best.unit
        self.times = best.grid.map { $0 * best.unit }
        return
      }
    }
    self.times = times
  }

  private static func spread(_ errors: [Double]) -> Double {
    let mean = errors.reduce(0, +) / Double(errors.count)
    return errors.reduce(0) { $0 + ($1 - mean) * ($1 - mean) }
  }

  func time(at index: Int) -> Int64 { times[index] }

  func lastDuration(until next: Int64?) -> Int64 {
    if let frameDuration { return frameDuration }
    if let next, let last = times.last, next > last { return next - last }
    let steps = zip(times, times.dropFirst()).map { $1 - $0 }.sorted()
    return steps.isEmpty ? 9_600 : steps[steps.count / 2]
  }

  private static let minimumFrames = 8
  // Ascending: 30 fps also fits the 60 fps grid.
  private static let rates: [Double] = [
    24_000 / 1_001, 24, 25, 30_000 / 1_001, 30, 48_000 / 1_001, 48, 50, 60_000 / 1_001, 60, 120_000 / 1_001, 120,
  ]
}
