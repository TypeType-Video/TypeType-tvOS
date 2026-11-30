import XCTest
@testable import TypeTypeIOS

@MainActor
final class LiveReactionPickerTests: XCTestCase {
  func testAKindNeverShowsTheSameReactionTwiceInARow() {
    let picker = LiveReactionPicker()
    var last = picker.pick(.error)
    for _ in 0..<30 {
      let next = picker.pick(.error)
      XCTAssertNotEqual(next, last)
      XCTAssertTrue(LiveReactionKind.error.names.contains(next))
      last = next
    }
  }

  func testEveryReactionShipsInTheBundle() {
    for kind in [LiveReactionKind.loading, .error, .membersOnly] {
      for name in kind.names {
        XCTAssertNotNil(Bundle.main.url(forResource: name, withExtension: "webp"), name)
      }
    }
  }
}
