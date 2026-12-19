import XCTest
@testable import TypeTypeIOS

@MainActor
final class LiveVideoReactionsTests: XCTestCase {
  private let url = "https://www.youtube.com/watch?v=video-1"
  private let favorite = """
  {"videoUrl":"https://www.youtube.com/watch?v=video-1","favoritedAt":1}
  """

  func testALikeAndADislikeReplaceEachOther() async throws {
    let client = client()
    let reactions = reactions(client)
    try await reactions.toggle(.like, for: url)
    XCTAssertEqual(reactions.reactions[url], .like)
    try await reactions.toggle(.dislike, for: url)
    XCTAssertEqual(reactions.reactions[url], .dislike)
    try await reactions.toggle(.dislike, for: url)
    XCTAssertNil(reactions.reactions[url])
    XCTAssertEqual(client.endpoints.map { "\($0.method.rawValue) \($0.path)" }, [
      "POST /favorites/\(url)", "POST /dislikes/\(url)", "DELETE /dislikes/\(url)"
    ])
  }

  func testEveryScreenOfTheVideoSeesTheChange() async throws {
    let reactions = reactions(client())
    let model = LiveVideoLibraryActionsViewModel(
      video: LiveVideoItemFixture.make(url: url), library: LiveLibraryServiceStub(),
      reactions: reactions, playlistService: LivePlaylistsServiceStub()
    )
    try await reactions.toggle(.dislike, for: url)
    XCTAssertEqual(model.reaction, .dislike)
  }

  func testARefusedChangeComesBack() async throws {
    let client = client()
    let reactions = reactions(client)
    try await reactions.toggle(.like, for: url)
    client.answer("/dislikes/\(url)", status: 500)
    do {
      try await reactions.toggle(.dislike, for: url)
      XCTFail("A refused change should be reported.")
    } catch {
      XCTAssertEqual(reactions.reactions[url], .like)
    }
  }

  func testLoadReadsBothLists() async throws {
    let client = client()
    client.answer("/dislikes", #"[{"videoUrl":"\#(url)","dislikedAt":1}]"#)
    let reactions = reactions(client)
    try await reactions.load(url)
    XCTAssertEqual(reactions.reactions[url], .dislike)
    XCTAssertTrue(reactions.offersDislike)
    client.answer("/favorites/status", #"{"isFavorite":true}"#)
    try await reactions.load(url)
    XCTAssertEqual(reactions.reactions[url], .like)
  }

  func testAnOlderInstanceOffersOnlyTheLike() async throws {
    let client = client()
    client.answer("/dislikes", status: 404)
    let reactions = reactions(client)
    try await reactions.load(url)
    XCTAssertFalse(reactions.offersDislike)
    reactions.clear()
    XCTAssertTrue(reactions.offersDislike)
  }

  func testTheLikedListFollows() async throws {
    let library = LiveLibraryServiceStub()
    let reactions = LiveVideoReactions(library: library, dislikes: nil)
    let list = LiveCollectionViewModel(kind: .favorites, service: library, reactions: reactions)
    await list.prepare()
    XCTAssertEqual(list.videos, [])
    try await reactions.toggle(.like, for: url)
    for _ in 0..<100 where list.videos.isEmpty { try await Task.sleep(for: .milliseconds(10)) }
    XCTAssertEqual(list.videos.map(\.url), [url])
    await list.remove(list.videos[0])
    XCTAssertNil(reactions.reactions[url])
  }

  private func client() -> JSONClientStub {
    JSONClientStub([
      "/favorites/\(url)": (201, favorite), "/dislikes/\(url)": (201, "{}"), "/dislikes": (200, "[]"),
      "/favorites/status": (200, #"{"isFavorite":false}"#)
    ])
  }

  private func reactions(_ client: JSONClientStub) -> LiveVideoReactions {
    LiveVideoReactions(library: LiveLibraryService(apiClient: client), dislikes: LiveDislikesService(apiClient: client))
  }
}
