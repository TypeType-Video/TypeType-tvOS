import XCTest
@testable import TypeTypeIOS

@MainActor
final class LivePlaybackQueuePagerTests: XCTestCase {
  func testPagesAreAskedOnlyNearTheEnd() async {
    var asked = 0
    var received: [String] = []
    let pager = LivePlaybackQueuePager()
    pager.reset(LivePlaybackQueueSource {
      asked += 1
      return LivePlaybackQueuePage(videos: Self.videos(30..<32), more: nil)
    })

    pager.follow(Self.queue(count: 30, at: 0)) { received += $0.map(\.id) }
    await Self.settle()
    XCTAssertEqual(asked, 0)

    pager.follow(Self.queue(count: 30, at: 20)) { received += $0.map(\.id) }
    pager.follow(Self.queue(count: 30, at: 21)) { received += $0.map(\.id) }
    await Self.settle()
    XCTAssertEqual(asked, 1)
    XCTAssertEqual(received, ["30", "31"])

    pager.follow(Self.queue(count: 32, at: 31)) { received += $0.map(\.id) }
    await Self.settle()
    XCTAssertEqual(asked, 1)
  }

  func testAClearedQueueDropsItsPages() async {
    var received = 0
    let pager = LivePlaybackQueuePager()
    pager.reset(LivePlaybackQueueSource {
      LivePlaybackQueuePage(videos: Self.videos(1..<2), more: nil)
    })
    pager.follow(Self.queue(count: 1, at: 0)) { _ in received += 1 }
    pager.reset()
    await Self.settle()
    XCTAssertEqual(received, 0)
  }

  func testAFailedPageIsAskedAgainAtTheNextVideo() async {
    var asked = 0
    var received = 0
    let pager = LivePlaybackQueuePager()
    pager.reset(LivePlaybackQueueSource {
      asked += 1
      if asked == 1 { throw URLError(.timedOut) }
      return LivePlaybackQueuePage(videos: Self.videos(2..<3), more: nil)
    })
    pager.follow(Self.queue(count: 2, at: 0)) { _ in received += 1 }
    await Self.settle()
    XCTAssertEqual(received, 0)
    pager.follow(Self.queue(count: 2, at: 1)) { _ in received += 1 }
    await Self.settle()
    XCTAssertEqual(received, 1)
  }

  private static func queue(count: Int, at index: Int) -> LivePlaybackQueueSnapshot {
    LivePlaybackQueueSnapshot(title: "", videos: videos(0..<count), currentIndex: index, repeatMode: .off, updatedAt: .now)
  }

  private static func videos(_ range: Range<Int>) -> [LiveVideoItem] {
    range.map { LiveVideoItemFixture.make(id: String($0), url: "https://video.test/\($0)") }
  }

  private static func settle() async {
    for _ in 0..<20 { await Task.yield() }
  }
}
