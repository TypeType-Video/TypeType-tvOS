import XCTest
@testable import TypeTypeIOS

@MainActor
final class LiveAccountPluginsTests: XCTestCase {
  private static let answer = """
  [{"id":"scrobbler","name":"Scrobbler","description":"Keeps a log","version":"1.0.0","tier":"community",
    "receives":["playback"],"fetch":["b.example","a.example"],"sockets":null,"enabled":true,"canStoreSecrets":true,
    "fields":[{"key":"token","label":"Token","type":"secret"},
              {"key":"private","label":"Private","type":"bool","default":true},
              {"key":"name","label":"Name","type":"string","default":"Me"}],
    "values":{"private":false},"secretsSet":{"token":true}}]
  """

  func testReadsWhatTheAccountSaved() async throws {
    let (model, _) = makeModel()
    await model.load()
    let plugin = try XCTUnwrap(model.plugins.first)
    XCTAssertEqual(plugin.hosts, ["a.example", "b.example"])
    XCTAssertFalse(plugin.isOfficial)
    XCTAssertTrue(plugin.hasSecrets)
    XCTAssertTrue(plugin.storesSecret(plugin.fields[0]))
    XCTAssertEqual(plugin.value(of: plugin.fields[1]), .bool(false))
    XCTAssertEqual(plugin.value(of: plugin.fields[2]), .text("Me"))
  }

  func testEveryChangeSendsOnlyItsOwnField() async throws {
    let (model, client) = makeModel()
    await model.load()
    let plugin = try XCTUnwrap(model.plugins.first)

    await model.turnOn(plugin)
    XCTAssertEqual(try body(client), ["acknowledged": true])
    await model.set(.text("secret"), for: plugin.fields[0], of: plugin)
    XCTAssertEqual(try body(client), ["secrets": ["token": "secret"]])
    await model.set(.none, for: plugin.fields[0], of: plugin)
    XCTAssertEqual(try body(client), ["secrets": ["token": NSNull()]])
    await model.set(.bool(true), for: plugin.fields[1], of: plugin)
    XCTAssertEqual(try body(client), ["settings": ["private": true]])
    await model.turnOff(plugin)
    XCTAssertEqual(client.endpoints.dropLast().last?.method, .delete)
    XCTAssertNil(model.error)
  }

  func testARefusedFieldIsNamedAndTheListIsReadAgain() async throws {
    let (model, client) = makeModel()
    await model.load()
    let plugin = try XCTUnwrap(model.plugins.first)
    client.answer("/plugins/account/scrobbler", status: 400, #"{"code":"plugin_field_invalid","field":"name"}"#)
    await model.set(.text("x"), for: plugin.fields[2], of: plugin)
    XCTAssertEqual(model.error?.contains("Name"), true)
    XCTAssertEqual(client.endpoints.last?.path, "/plugins/account")
  }

  func testAnOlderInstanceShowsNoPlugin() async {
    let model = LiveAccountPluginsModel(service: LiveAccountPluginsService(apiClient: JSONClientStub()))
    await model.load()
    XCTAssertTrue(model.plugins.isEmpty)
    XCTAssertNil(model.error)
  }

  private func makeModel() -> (LiveAccountPluginsModel, JSONClientStub) {
    let client = JSONClientStub([
      "/plugins/account": (200, Self.answer),
      "/plugins/account/scrobbler": (204, ""),
    ])
    return (LiveAccountPluginsModel(service: LiveAccountPluginsService(apiClient: client)), client)
  }

  private func body(_ client: JSONClientStub) throws -> NSDictionary {
    let data = try XCTUnwrap(client.endpoints.last { $0.method == .put }?.body)
    return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? NSDictionary)
  }
}
