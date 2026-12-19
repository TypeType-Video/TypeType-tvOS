import Foundation

// YouTube refuses the instance for now, and the server says when to ask again.
struct LiveProviderBlock: Equatable, Sendable {
  let isRecovering: Bool
  let retryAfterMilliseconds: Int64

  init(isRecovering: Bool, retryAfterMilliseconds: Int64) {
    self.isRecovering = isRecovering
    self.retryAfterMilliseconds = retryAfterMilliseconds
  }

  init?(status: Int, code: String?, data: Data, retryAfterSeconds: Int64? = nil) {
    guard status == 503, code == "provider_access_blocked" else { return nil }
    let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
    let retryAfter = (json?["retryAfterMs"] as? NSNumber)?.int64Value ?? retryAfterSeconds.map { $0 * 1_000 }
    guard let retryAfter else { return nil }
    self.init(isRecovering: json?["recovering"] as? Bool == true, retryAfterMilliseconds: retryAfter)
  }

  var delay: Duration {
    .milliseconds(max(retryAfterMilliseconds, 1_000))
  }

  static let longestWait: Duration = .seconds(900)

  // Asks again when the server said to, until it accepts. `onWait` hears nil once the wait is over, whatever its end.
  static func waitOut<T>(
    longest: Duration = longestWait,
    sleep: (Duration) async throws -> Void = { try await Task.sleep(for: $0) },
    onWait: (LiveProviderBlock?) async -> Void,
    _ work: () async throws -> T
  ) async throws -> T {
    var waited = Duration.zero
    while true {
      do {
        let value = try await work()
        if waited > .zero { await onWait(nil) }
        return value
      } catch {
        guard case let NetworkError.providerBlocked(block) = error, waited + block.delay <= longest else {
          if waited > .zero { await onWait(nil) }
          throw error
        }
        waited += block.delay
        await onWait(block)
        do {
          try await sleep(block.delay)
        } catch {
          await onWait(nil)
          throw error
        }
      }
    }
  }
}
