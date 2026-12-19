import Foundation

// How far the server is with the first feed of an account. Held means YouTube refuses the server for now.
struct LiveFeedWait: Decodable, Equatable {
  let channels: Int
  let elapsedMilliseconds: Int64
  let remainingMilliseconds: Int64
  let held: Bool

  // A wait of a few seconds keeps its grey cards.
  var isLong: Bool {
    held || elapsedMilliseconds >= 5_000 || (elapsedMilliseconds >= 3_000 && remainingMilliseconds >= 2_000)
  }

  var secondsLeft: Int {
    Int((max(remainingMilliseconds, 0) + 4_999) / 5_000 * 5)
  }

  var title: String {
    held
      ? String(localized: "YouTube is making things wait")
      : String(localized: "Fetching videos from your \(channels) channels")
  }

  var detail: String {
    if held { return String(localized: "TypeType keeps trying by itself. You can leave this page, your videos will be here.") }
    return secondsLeft > 5
      ? String(localized: "About \(secondsLeft) more seconds. You can leave this page, it keeps going.")
      : String(localized: "Almost there.")
  }

  private enum CodingKeys: String, CodingKey {
    case channels
    case elapsedMilliseconds = "elapsedMs"
    case remainingMilliseconds = "remainingMs"
    case held
  }
}
