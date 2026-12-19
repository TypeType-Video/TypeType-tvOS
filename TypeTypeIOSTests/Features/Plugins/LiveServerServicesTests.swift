import XCTest
@testable import TypeTypeIOS

@MainActor
final class LiveServerServicesTests: XCTestCase {
  private static let answer = """
  [{"id":0,"name":"YouTube","kind":"builtin","capabilities":["search"],"urlHosts":["youtube.com"],"available":true},
   {"id":1000,"name":"PeerTube","kind":"plugin","capabilities":["search","trending"],"urlHosts":["tube.example"],
    "icon":"/plugins/icons/1000?v=1","available":true},
   {"id":1001,"name":"Radio","kind":"plugin","capabilities":["streams"],"urlHosts":["radio.example"],"available":true},
   {"id":1002,"name":"Broken","kind":"plugin","capabilities":["search"],"urlHosts":[],"available":false}]
  """

  func testPluginsJoinTheServicesTheyCanFill() async {
    let selection = makeSelection(JSONClientStub(["/services": (200, Self.answer)]))
    await selection.refreshPlugins()

    XCTAssertEqual(selection.services.map(\.id), [0, 5, 1000, 1001])
    XCTAssertEqual(selection.searchServices.map(\.id), [0, 5, 1000])
    XCTAssertEqual(selection.homeServices.map(\.id), [0, 5, 1000])
    XCTAssertEqual(selection.service(hosting: "https://www.tube.example/w/abc")?.name, "PeerTube")
    XCTAssertNil(selection.service(hosting: "https://nottube.example/w/abc"))
  }

  func testAnInstanceWithoutPluginsKeepsItsServices() async {
    for (status, body) in [(404, ""), (405, ""), (501, ""), (200, "<html></html>"), (200, "[]")] {
      let selection = makeSelection(JSONClientStub(["/services": (status, body)]))
      await selection.refreshPlugins()
      XCTAssertEqual(selection.services.map(\.id), [0, 5])
      XCTAssertFalse(selection.selectedPluginIsPending)
    }
  }

  func testAChosenPluginWaitsForTheListAndLeavesWithIt() async {
    let defaults = makeDefaults()
    defaults.set(1000, forKey: "live.selected-video-service")
    let client = JSONClientStub(["/services": (503, "")])
    let selection = makeSelection(client, defaults: defaults)
    await selection.refreshPlugins()
    XCTAssertEqual(selection.homeServiceID, 1000)
    XCTAssertTrue(selection.selectedPluginIsPending)

    client.answer("/services", Self.answer)
    await selection.refreshPlugins()
    XCTAssertEqual(selection.homeServiceID, 1000)
    XCTAssertFalse(selection.selectedPluginIsPending)

    let removed = makeSelection(JSONClientStub(["/services": (200, "[]")]), defaults: defaults)
    await removed.refreshPlugins()
    XCTAssertEqual(removed.selectedID, 0)
  }

  func testHiddenHomeServicesAreRememberedPerServerAndOneStays() async throws {
    let defaults = makeDefaults()
    let client = JSONClientStub(["/services": (200, Self.answer)])
    let selection = makeSelection(client, defaults: defaults)
    await selection.refreshPlugins()
    let services = selection.homeCandidates
    XCTAssertTrue(selection.setShownOnHome(false, services[0]))
    XCTAssertTrue(selection.setShownOnHome(false, services[1]))
    XCTAssertFalse(selection.setShownOnHome(false, services[2]))
    XCTAssertEqual(selection.homeServices.map(\.id), [1000])
    XCTAssertEqual(selection.homeServiceID, 1000)
    XCTAssertEqual(selection.searchServiceID, 0)

    let again = makeSelection(client, defaults: defaults)
    XCTAssertEqual(again.hiddenHomeIDs, [0, 5])
    again.configure(supportedServiceIDs: [0, 5], serverID: "other")
    XCTAssertEqual(again.homeServices.map(\.id), [0, 5])
  }

  func testHomeRowsAskEveryBuiltInServiceUnlessTheViewerHidIt() async {
    let selection = makeSelection(JSONClientStub(["/services": (200, Self.answer)]))
    let before = await selection.shownOnShelves()
    XCTAssertEqual(before.map(\.id), [0, 5, 6, 1000])
    selection.setShownOnHome(false, VideoService.service(for: 0))
    let after = await selection.shownOnShelves()
    XCTAssertEqual(after.map(\.id), [5, 6, 1000])
  }

  private func makeSelection(_ client: JSONClientStub, defaults: UserDefaults? = nil) -> LiveServiceSelection {
    let selection = LiveServiceSelection(
      settingsService: LiveSettingsService(apiClient: client),
      defaults: defaults ?? makeDefaults(),
      catalog: LiveServerServicesService(apiClient: client)
    )
    selection.configure(supportedServiceIDs: [0, 5], serverID: "server")
    return selection
  }

  private func makeDefaults() -> UserDefaults {
    UserDefaults(suiteName: "LiveServerServicesTests.\(UUID().uuidString)") ?? .standard
  }
}
