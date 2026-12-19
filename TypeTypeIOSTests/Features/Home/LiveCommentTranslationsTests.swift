import XCTest
@testable import TypeTypeIOS

@MainActor
final class LiveCommentTranslationsTests: XCTestCase {
  func testATranslationIsAskedOnceAndTheOriginalComesBack() async {
    let translations = LiveCommentTranslations(language: "fr-FR")
    let comment = comment("This video explains everything very well")
    var asked = 0
    translations.toggle(comment)
    XCTAssertEqual(translations.state(of: comment), .loading)
    await translations.drain { _ in asked += 1; return "Cette vidéo explique tout" }
    XCTAssertEqual(translations.text(of: comment), "Cette vidéo explique tout")
    translations.toggle(comment)
    XCTAssertEqual(translations.text(of: comment), comment.displayText)
    translations.toggle(comment)
    XCTAssertEqual(translations.text(of: comment), "Cette vidéo explique tout")
    XCTAssertEqual(asked, 1)
  }

  func testAnInstanceWithoutTranslationStopsOfferingIt() async {
    let translations = LiveCommentTranslations(language: "fr-FR")
    let comment = comment("This video explains everything very well")
    XCTAssertTrue(translations.offers(comment))
    translations.toggle(comment)
    await translations.drain { _ in throw NetworkError.statusCode(404, nil) }
    XCTAssertNil(translations.state(of: comment))
    XCTAssertFalse(translations.offers(comment))
  }

  func testAFailureCanBeTriedAgain() async {
    let translations = LiveCommentTranslations(language: "fr-FR")
    let comment = comment("This video explains everything very well")
    translations.toggle(comment)
    await translations.drain { _ in throw NetworkError.transport }
    XCTAssertEqual(translations.state(of: comment), .failed)
    translations.toggle(comment)
    await translations.drain { _ in "Tout est clair" }
    XCTAssertEqual(translations.state(of: comment), .translated("Tout est clair"))
  }

  func testACancelledPassLeavesTheCommentToTheNextOne() async {
    let translations = LiveCommentTranslations(language: "fr-FR")
    let comment = comment("This video explains everything very well")
    translations.toggle(comment)
    let pass = Task { await translations.drain { _ in try await Task.sleep(for: .seconds(30)); return "" } }
    await Task.yield()
    pass.cancel()
    await pass.value
    XCTAssertEqual(translations.state(of: comment), .loading)
    await translations.drain { _ in "Tout est clair" }
    XCTAssertEqual(translations.state(of: comment), .translated("Tout est clair"))
  }

  func testNothingIsOfferedWithoutWordsOrInTheSameLanguage() {
    let translations = LiveCommentTranslations(language: "fr-FR")
    XCTAssertFalse(translations.offers(comment("👏👏 12:04")))
    XCTAssertFalse(translations.offers(comment("https://example.test/page")))
    XCTAssertFalse(translations.offers(comment("Cette vidéo explique vraiment très bien le sujet, merci beaucoup")))
  }

  func testTheServiceSendsTheTextAndTheLanguage() async throws {
    let client = JSONClientStub(["/comments/translate": (200, #"{"text":"Bonjour"}"#)])
    let answer = try await LiveCommentsService(apiClient: client).translate("Hello", to: "fr-FR")
    XCTAssertEqual(answer, "Bonjour")
    XCTAssertEqual(client.sentBody, ["text": "Hello", "language": "fr-FR"])
  }

  private func comment(_ text: String) -> LiveCommentItem {
    LiveCommentItem(
      id: "c1", text: text, author: "Someone", authorURL: "", authorAvatarURL: "", likeCount: 0, textualLikeCount: "0",
      publishedTime: "", publishedAt: nil, isHeartedByUploader: false, isPinned: false, uploaderVerified: false,
      replyCount: 0, repliesPage: nil
    )
  }
}
