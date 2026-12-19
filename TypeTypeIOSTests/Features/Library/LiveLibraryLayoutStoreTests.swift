import XCTest
@testable import TypeTypeIOS

@MainActor
final class LiveLibraryLayoutStoreTests: XCTestCase {
  private let suite = "LiveLibraryLayoutStoreTests"
  private var defaults = UserDefaults.standard
  private var scope: String? = "server:user"

  override func setUp() async throws {
    defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
    defaults.removePersistentDomain(forName: suite)
  }

  override func tearDown() async throws {
    defaults.removePersistentDomain(forName: suite)
  }

  func testRefreshAdoptsTheAccountLayoutAndRemembersIt() async {
    let service = LayoutServiceStub(items: [item("downloads"), item("history", false)])
    let store = makeStore(service)
    await store.refresh()
    XCTAssertEqual(store.visibleSections, [.downloads, .favorites, .watchLater, .playlists])
    XCTAssertEqual(makeStore(service).visibleSections, store.visibleSections)
    XCTAssertTrue(service.saves.isEmpty)
  }

  func testSavingKeepsWhatAnotherClientStoredMeanwhile() async {
    let service = LayoutServiceStub(items: [])
    let store = makeStore(service)
    await store.refresh()
    service.items = [item("saved-playlists", false), item("history")]
    store.toggle(.history)
    await store.refresh()
    XCTAssertEqual(service.saves.last?.first, item("saved-playlists", false))
    XCTAssertEqual(service.saves.last?.dropFirst().first, item("history", false))
  }

  func testQuickChangesAreSavedOnce() async throws {
    let service = LayoutServiceStub(items: [])
    let store = makeStore(service, uploadDelay: .milliseconds(50))
    store.move(.downloads, by: -1)
    store.move(.downloads, by: -1)
    for _ in 0..<100 where service.saves.isEmpty {
      try await Task.sleep(for: .milliseconds(20))
    }
    try await Task.sleep(for: .milliseconds(100))
    XCTAssertEqual(service.saves.map { $0.map(\.id) }, [["history", "favorites", "downloads", "watch-later", "playlists"]])
  }

  func testOfflineChangeIsSentAtTheNextRefresh() async {
    let service = LayoutServiceStub(items: [])
    service.error = NetworkError.transport
    let store = makeStore(service)
    store.toggle(.favorites)
    await store.refresh()
    service.error = nil
    let relaunched = makeStore(service)
    XCTAssertFalse(relaunched.visibleSections.contains(.favorites))
    await relaunched.refresh()
    XCTAssertEqual(service.saves.count, 1)
    await relaunched.refresh()
    XCTAssertEqual(service.saves.count, 1)
  }

  func testServerWithoutLayoutsKeepsTheOrderOnTheDevice() async {
    let service = LayoutServiceStub(items: nil)
    let store = makeStore(service)
    store.move(.history, by: 1)
    await store.refresh()
    XCTAssertEqual(store.visibleSections.first, .favorites)
    XCTAssertEqual(makeStore(service).visibleSections.first, .favorites)
    XCTAssertTrue(service.saves.isEmpty)
  }

  func testLayoutNeverReachesAnotherAccount() async {
    let service = LayoutServiceStub(items: [])
    let store = makeStore(service)
    store.toggle(.history)
    scope = "server:other"
    await store.refresh()
    XCTAssertTrue(service.saves.isEmpty)
    XCTAssertEqual(makeStore(service).visibleSections, LiveLibrarySection.allCases)
  }

  func testResetGoesBackToTheDefaultOrderWithoutErasingOtherClients() async {
    let service = LayoutServiceStub(items: [item("saved-playlists", false), item("downloads"), item("history", false)])
    let store = makeStore(service)
    await store.refresh()
    store.reset()
    await store.refresh()
    XCTAssertTrue(store.isDefault)
    XCTAssertEqual(service.saves.last?.first, item("saved-playlists", false))
    XCTAssertEqual(service.saves.last?.dropFirst().map(\.id), LiveLibrarySection.allCases.map(\.layoutID))
  }

  func testOpeningAHiddenSectionFallsBackToTheFirstVisibleOne() {
    let store = makeStore(LayoutServiceStub(items: nil))
    store.toggle(.history)
    XCTAssertEqual(store.opening(.history), .favorites)
    XCTAssertEqual(store.opening(.downloads), .downloads)
  }

  private func makeStore(_ service: LayoutServiceStub, uploadDelay: Duration = .seconds(60)) -> LiveLibraryLayoutStore {
    LiveLibraryLayoutStore(service: service, currentScope: { [weak self] in self?.scope }, defaults: defaults, uploadDelay: uploadDelay)
  }

  private func item(_ id: String, _ visible: Bool = true) -> LiveLibraryLayoutItem {
    LiveLibraryLayoutItem(id: id, visible: visible)
  }
}

private final class LayoutServiceStub: LiveLibraryLayoutServiceProtocol {
  var items: [LiveLibraryLayoutItem]?
  var error: Error?
  var saves: [[LiveLibraryLayoutItem]] = []

  init(items: [LiveLibraryLayoutItem]?) {
    self.items = items
  }

  func items() async throws -> [LiveLibraryLayoutItem]? {
    if let error { throw error }
    return items
  }

  func save(_ items: [LiveLibraryLayoutItem]) async throws {
    if let error { throw error }
    saves.append(items)
    self.items = items
  }
}
