import XCTest
@testable import TypeTypeIOS

final class LivePluginLinkTests: XCTestCase {
  private let server = URL(string: "https://instance.example/api")
  private let video = "https://tube.example/w/abc"
  private var plugins: [VideoService] {
    var plugin = VideoService.service(for: 1000)
    plugin.urlHosts = ["tube.example"]
    return [plugin]
  }

  func testSharedLinksNameThePluginVideoWithoutItsScheme() {
    XCTAssertEqual(
      LiveShareURLBuilder.video(serverURL: server, sourceURL: video)?.absoluteString,
      "https://instance.example/watch?v=tube.example/w/abc"
    )
    XCTAssertEqual(
      LiveShareURLBuilder.video(serverURL: server, sourceURL: "https://www.youtube.com/watch?v=abc")?.query()?.hasPrefix("v=https"),
      true
    )
  }

  func testASharedLinkOpensTheSameVideo() throws {
    for value in ["https://instance.example/watch?v=tube.example/w/abc", "https://instance.example/watch?v=\(video)",
                  "typetype://open?url=https%3A%2F%2Finstance.example%2Fwatch%3Fv%3Dtube.example%2Fw%2Fabc"] {
      guard case let .video(item) = LiveMediaLinkResolver.destination(for: try XCTUnwrap(URL(string: value)), serverURL: server)
      else { return XCTFail(value) }
      XCTAssertEqual(item.url, video)
    }
  }

  func testPluginPagesOpenOnlyWhenTheInstanceHasThePlugin() throws {
    let url = try XCTUnwrap(URL(string: video))
    guard case let .video(item) = LiveMediaLinkResolver.destination(for: url, serverURL: server, plugins: plugins)
    else { return XCTFail("The plugin's video should open here.") }
    XCTAssertEqual(item.url, video)
    XCTAssertNil(LiveMediaLinkResolver.destination(for: url, serverURL: server))
    let shared = try XCTUnwrap(URL(string: "typetype://open?url=https%3A%2F%2Ftube.example%2Fw%2Fabc"))
    guard case .video = LiveMediaLinkResolver.destination(for: shared, serverURL: server, plugins: plugins)
    else { return XCTFail("A link sent to the app should open the same way.") }
    let home = try XCTUnwrap(URL(string: "https://tube.example/about"))
    XCTAssertNil(LiveMediaLinkResolver.destination(for: home, serverURL: server, plugins: plugins))
  }

  func testUnsafeParametersNeverBecomeLinks() {
    for value in ["abc", "http://tube.example/w/abc", "javascript:alert(1)", "tube.example", "www.youtube.com/watch"] {
      XCTAssertNil(LivePluginLink.sourceURL(from: value), value)
    }
  }
}
