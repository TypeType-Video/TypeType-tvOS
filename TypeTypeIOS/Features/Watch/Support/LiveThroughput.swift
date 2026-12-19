import Foundation

// How fast the instance has been delivering media lately. Nothing known means nothing against a better quality.
final class LiveThroughput: @unchecked Sendable {
  private struct Transfer {
    let bytes: Int
    let seconds: TimeInterval
    let date: Date
  }

  private let lock = NSLock()
  private var transfers: [Transfer] = []

  func note(bytes: Int, seconds: TimeInterval, at date: Date = Date()) {
    guard bytes >= Self.smallestTransfer, seconds > 0 else { return }
    lock.withLock {
      transfers.append(Transfer(bytes: bytes, seconds: seconds, date: date))
      transfers.removeFirst(max(transfers.count - Self.remembered, 0))
    }
  }

  func bitsPerSecond(at date: Date = Date()) -> Double? {
    let recent = lock.withLock { transfers.filter { date.timeIntervalSince($0.date) < Self.lifetime } }
    guard recent.count >= 2 else { return nil }
    // The instance's own wait for the media is part of every transfer: the fastest is the closest to the truth.
    return recent.map { Double($0.bytes) * 8 / $0.seconds }.max()
  }

  // What the connection does now, for a player that just ran dry.
  func latestBitsPerSecond(at date: Date = Date()) -> Double? {
    let latest = lock.withLock { transfers.suffix(2).filter { date.timeIntervalSince($0.date) < Self.lifetime } }
    guard latest.count == 2 else { return nil }
    return latest.map { Double($0.bytes) * 8 / $0.seconds }.max()
  }

  func carries(_ bitrate: Int?, at date: Date = Date()) -> Bool {
    guard let bitrate, bitrate > 0, let available = bitsPerSecond(at: date) else { return true }
    return available >= Double(bitrate) * Self.margin
  }

  // Sound and short segments are mostly waiting time.
  private static let smallestTransfer = 250_000
  private static let remembered = 8
  private static let lifetime: TimeInterval = 600
  private static let margin = 1.3
}
