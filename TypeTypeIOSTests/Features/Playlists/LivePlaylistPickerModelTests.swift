import XCTest
@testable import TypeTypeIOS

@MainActor
final class LivePlaylistPickerModelTests: XCTestCase {
  private let video = LiveVideoItemFixture.make()

  func testTicksComeFromThePlaylistsAndToggleInPlace() async {
    let service = LivePlaylistsServiceStub()
    service.playlistItems = [
      LivePlaylist(
        id: "held", name: "Held", videos: [LiveLibraryFixtures.playlistVideo(url: video.url, title: video.title)]
      ),
      LivePlaylist(id: "empty", name: "Empty"),
    ]
    let model = LivePlaylistPickerModel(video: video, service: service)

    await model.load()
    XCTAssertEqual(model.state, .loaded)
    XCTAssertEqual(model.playlists.map(model.holds), [true, false])

    await model.toggle(model.playlists[0])
    await model.toggle(model.playlists[1])

    XCTAssertEqual(model.playlists.map(model.holds), [false, true])
    XCTAssertEqual(model.playlists.map(\.videoCount), [0, 1])
    XCTAssertEqual(service.actions, ["remove:held:\(video.url)", "add:empty:\(video.url)"])
  }

  func testAPlaylistNotReadYetCannotBeToggled() async {
    let service = LivePlaylistsServiceStub()
    let model = LivePlaylistPickerModel(video: video, service: service)
    let unread = LivePlaylist(id: "unread", name: "Unread", videoCount: 3)

    XCTAssertNil(model.holds(unread))
    await model.toggle(unread)
    XCTAssertTrue(service.actions.isEmpty)
  }

  func testCreatingAddsTheVideoRightAway() async {
    let service = LivePlaylistsServiceStub()
    let model = LivePlaylistPickerModel(video: video, service: service)
    await model.load()

    await model.create(name: "   ")
    XCTAssertTrue(model.playlists.isEmpty)
    await model.create(name: " Evening ")

    XCTAssertEqual(model.playlists.map(\.name), ["Evening"])
    XCTAssertEqual(model.playlists.map(model.holds), [true])
    XCTAssertEqual(service.actions, ["create:Evening", "add:created:\(video.url)"])
  }
}
