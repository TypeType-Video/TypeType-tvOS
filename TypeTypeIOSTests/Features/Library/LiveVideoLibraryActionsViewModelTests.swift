import XCTest
@testable import TypeTypeIOS

@MainActor
final class LiveVideoLibraryActionsViewModelTests: XCTestCase {
  func testPrepareAndAllVideoMutationsStaySynchronized() async {
    let video = LiveVideoItemFixture.make()
    let library = LiveLibraryServiceStub()
    library.favoriteItems = [LiveLibraryFixtures.favorite(url: video.url)]
    let viewModel = LiveVideoLibraryActionsViewModel(
      video: video,
      library: library,
      reactions: LiveVideoReactions(library: library, dislikes: nil)
    )

    await viewModel.prepare()
    XCTAssertEqual(viewModel.reaction, .like)
    XCTAssertFalse(viewModel.isInWatchLater)

    await viewModel.toggle(.like)
    await viewModel.toggleWatchLater()

    XCTAssertNil(viewModel.reaction)
    XCTAssertTrue(viewModel.isInWatchLater)
  }
}
