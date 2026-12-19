import XCTest
@testable import TypeTypeIOS

@MainActor
final class LivePageFeedbackTests: XCTestCase {
  override func tearDown() {
    URLProtocolStub.reset()
    super.tearDown()
  }

  func testARefusalCarriesItsReasonAndCommentThenThanks() async {
    let service = PageFeedbackStub()
    let model = LivePageFeedbackModel(service: service)
    model.reason = .old
    model.comment = "  Less news \n"
    let failure = await model.send(suits: false)
    XCTAssertNil(failure)
    XCTAssertEqual(model.state, .thanked)
    XCTAssertEqual(service.opinions, [LivePageOpinion(suits: false, reason: .old, comment: "Less news")])
    _ = await model.send(suits: true)
    XCTAssertEqual(service.opinions.count, 1)
    model.reset()
    XCTAssertEqual(model.state, .asking)
    XCTAssertNil(model.reason)
    XCTAssertEqual(model.comment, "")
  }

  func testAFailureAsksAgainAndKeepsWhatWasWritten() async {
    let service = PageFeedbackStub()
    service.fails = true
    let model = LivePageFeedbackModel(service: service)
    model.comment = "Too many trailers"
    let failure = await model.send(suits: false)
    XCTAssertNotNil(failure)
    XCTAssertEqual(model.state, .asking)
    XCTAssertEqual(model.comment, "Too many trailers")
  }

  func testPageOpinionUsesTheServerContract() async throws {
    var bodies: [[String: String]] = []
    URLProtocolStub.register { request in
      XCTAssertEqual(request.url?.path, "/api/recommendations/feedback")
      bodies.append(try JSONDecoder().decode([String: String].self, from: XCTUnwrap(URLProtocolStub.bodyData(from: request))))
      let response = try XCTUnwrap(HTTPURLResponse(url: XCTUnwrap(request.url), statusCode: 200, httpVersion: nil, headerFields: nil))
      return (response, Data(#"{"id":"1"}"#.utf8))
    }
    let configuration = URLSessionConfiguration.ephemeral
    configuration.protocolClasses = [URLProtocolStub.self]
    let service = LiveRecommenderFeedbackService(apiClient: URLSessionAPIClient(
      serverURLProvider: { URL(string: "https://example.test/api") },
      accessTokenProvider: { "token" },
      session: URLSession(configuration: configuration)
    ))
    try await service.ratePage(LivePageOpinion(suits: true))
    try await service.ratePage(LivePageOpinion(suits: false, reason: .missing, comment: "Where is my music?"))
    XCTAssertEqual(bodies, [
      ["kind": "page", "verdict": "good"],
      ["kind": "page", "verdict": "bad", "reason": "missing", "comment": "Where is my music?"],
    ])
  }
}

@MainActor
private final class PageFeedbackStub: LiveRecommenderFeedbackServiceProtocol {
  var fails = false
  private(set) var opinions: [LivePageOpinion] = []

  func refuse(_ video: LiveVideoItem, reason: LiveRefusalReason?) async throws -> String { "" }
  func withdraw(id: String) async throws {}

  func ratePage(_ opinion: LivePageOpinion) async throws {
    if fails { throw NetworkError.transport }
    opinions.append(opinion)
  }
}
