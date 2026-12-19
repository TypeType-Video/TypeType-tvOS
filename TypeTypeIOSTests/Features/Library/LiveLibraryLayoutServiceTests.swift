import XCTest
@testable import TypeTypeIOS

final class LiveLibraryLayoutServiceTests: XCTestCase {
  func testReadsAndWritesTheAccountLayout() async throws {
    let client = LayoutClient()
    let service = LiveLibraryLayoutService(apiClient: client)
    let items = try await service.items()
    XCTAssertEqual(items, [LiveLibraryLayoutItem(id: "watch-later", visible: false)])

    try await service.save([LiveLibraryLayoutItem(id: "history", visible: true)])
    let saved = try XCTUnwrap(client.endpoints.last)
    XCTAssertEqual(saved.path, "/settings/layouts/library")
    XCTAssertEqual(saved.method, .put)
    XCTAssertTrue(saved.requiresAuth)
    let body = try JSONSerialization.jsonObject(with: XCTUnwrap(saved.body)) as? [String: [[String: AnyHashable]]]
    XCTAssertEqual(body, ["items": [["id": "history", "visible": true]]])
  }

  func testOlderServerHasNoLayout() async throws {
    let client = LayoutClient()
    client.status = 404
    let items = try await LiveLibraryLayoutService(apiClient: client).items()
    XCTAssertNil(items)
  }
}

private final class LayoutClient: APIClient, @unchecked Sendable {
  var endpoints: [APIEndpoint] = []
  var status = 200

  func request<T: Decodable>(_ endpoint: APIEndpoint, as type: T.Type) async throws -> T {
    let data = try await requestData(endpoint)
    return try JSONDecoder().decode(T.self, from: data)
  }

  func request(_ endpoint: APIEndpoint) async throws {
    _ = try await requestData(endpoint)
  }

  func requestData(_ endpoint: APIEndpoint) async throws -> Data {
    endpoints.append(endpoint)
    guard status == 200 else { throw NetworkError.statusCode(status, nil) }
    return Data(#"{"items":[{"id":"watch-later","visible":false}]}"#.utf8)
  }
}
