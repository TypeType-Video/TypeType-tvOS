import XCTest
@testable import TypeTypeIOS

final class LiveSessionRenewalTests: XCTestCase {
  func testCallersAtTheSameTimeShareOneRenewal() async throws {
    let renewal = LiveSessionRenewal()
    let server = RenewalServerStub()

    async let first = renewal.run { try await server.renew() }
    async let second = renewal.run { try await server.renew() }
    async let third = renewal.run { try await server.renew() }
    let tokens = try await [first, second, third]

    XCTAssertEqual(tokens, ["token-1", "token-1", "token-1"])
    let later = try await renewal.run { try await server.renew() }
    XCTAssertEqual(later, "token-2")
  }

  func testAClosedScreenDoesNotCutTheRenewal() async throws {
    let renewal = LiveSessionRenewal()
    let server = RenewalServerStub()

    let screen = Task { try await renewal.run { try await server.renew() } }
    try await Task.sleep(for: .milliseconds(30))
    screen.cancel()
    await renewal.settle()

    let finished = await server.finished
    XCTAssertEqual(finished, 1)
  }

  func testAFailedRenewalLetsTheNextOneRun() async throws {
    let renewal = LiveSessionRenewal()
    let server = RenewalServerStub()

    do {
      _ = try await renewal.run { throw NetworkError.transport }
      XCTFail("The failure should reach the caller.")
    } catch {}

    let token = try await renewal.run { try await server.renew() }
    XCTAssertEqual(token, "token-1")
  }
}

private actor RenewalServerStub {
  private(set) var finished = 0

  func renew() async throws -> String {
    try await Task.sleep(for: .milliseconds(120))
    finished += 1
    return "token-\(finished)"
  }
}
