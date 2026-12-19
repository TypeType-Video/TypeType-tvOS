import XCTest
@testable import TypeTypeIOS

final class LiveLibraryLayoutTests: XCTestCase {
  func testEmptyLayoutIsTheDefaultOrder() {
    XCTAssertEqual(LiveLibraryLayout.rows(from: []).visibleSections, LiveLibrarySection.allCases)
  }

  func testSavedOrderComesFirstAndMissingSectionsFollowVisible() {
    let rows = LiveLibraryLayout.rows(from: [item("downloads"), item("saved-playlists"), item("history", false), item("downloads", false)])
    XCTAssertEqual(rows.map(\.section), [.downloads, .history, .favorites, .watchLater, .playlists])
    XCTAssertEqual(rows.visibleSections, [.downloads, .favorites, .watchLater, .playlists])
  }

  func testOneSectionIsAlwaysVisible() {
    let hidden = LiveLibrarySection.allCases.map { item($0.layoutID, false) }
    var rows = LiveLibraryLayout.rows(from: hidden)
    XCTAssertEqual(rows.visibleSections, [.history])
    XCTAssertFalse(rows.canToggle(.history))
    XCTAssertEqual(rows.toggling(.history), rows)
    rows = rows.toggling(.downloads).toggling(.history)
    XCTAssertEqual(rows.visibleSections, [.downloads])
  }

  func testMovingStopsAtTheEnds() {
    let rows = LiveLibraryLayout.defaultRows
    XCTAssertEqual(rows.moving(.history, by: -1), rows)
    XCTAssertEqual(rows.moving(.downloads, by: 1), rows)
    XCTAssertEqual(rows.moving(.favorites, by: -1).map(\.section).prefix(2), [.favorites, .history])
  }

  func testSectionsOfOtherClientsKeepTheirPlaceAndVisibility() {
    let saved = [item("history"), item("saved-playlists", false), item("favorites"), item("podcasts")]
    let rows = LiveLibraryLayout.rows(from: saved).moving(.favorites, by: -1)
    let items = LiveLibraryLayout.items(from: rows, keeping: saved)
    XCTAssertEqual(items.map(\.id), ["favorites", "saved-playlists", "history", "podcasts", "watch-later", "playlists", "downloads"])
    XCTAssertEqual(items[1], item("saved-playlists", false))
  }

  func testLayoutStaysWithinTheServerLimit() {
    let saved = (0..<40).map { item("other-\($0)") }
    let items = LiveLibraryLayout.items(from: LiveLibraryLayout.defaultRows, keeping: saved)
    XCTAssertEqual(items.count, 40)
    XCTAssertEqual(items.suffix(5).map(\.id), ["history", "favorites", "watch-later", "playlists", "downloads"])
  }

  private func item(_ id: String, _ visible: Bool = true) -> LiveLibraryLayoutItem {
    LiveLibraryLayoutItem(id: id, visible: visible)
  }
}
