import UserNotifications
import XCTest
@testable import TypeTypeIOS

final class LiveLocalNotificationPosterTests: XCTestCase {
  func testOnlyUnreadItemsNewerThanTheMarkArePostedOldestFirst() throws {
    let items = try [
      notification(id: "old", createdAt: 100, read: false),
      notification(id: "read", createdAt: 300, read: true),
      notification(id: "newer", createdAt: 400, read: false),
      notification(id: "new", createdAt: 250, read: false),
    ]

    let fresh = LiveLocalNotificationPoster.fresh(items, after: 200)

    XCTAssertEqual(fresh.map(\.id), ["new", "newer"])
  }

  func testABurstIsCappedToTheNewest() throws {
    let items = try (1...9).map { try notification(id: "n\($0)", createdAt: Int64($0), read: false) }

    let fresh = LiveLocalNotificationPoster.fresh(items, after: 0)

    XCTAssertEqual(fresh.map(\.id), ["n5", "n6", "n7", "n8", "n9"])
  }

  func testTheRequestOpensTheVideoThroughTheTypeTypeLink() throws {
    let item = try notification(id: "n1", createdAt: 1, read: false)

    let request = LiveLocalNotificationPoster.request(for: item)

    XCTAssertEqual(request.identifier, "n1")
    XCTAssertEqual(request.content.title, "TypeType")
    XCTAssertEqual(request.content.userInfo["url"] as? String, item.deepLinkURL?.absoluteString)
  }

  func testATwitchLiveAlertOpensTheChannelLiveAndNamesItsCategory() throws {
    // The shape a server with live alerts sends: an empty video, the stream in `live`.
    let json = #"""
      {"id":"a1","type":"twitch_live_started","title":"Sculpting a dragon","createdAt":2,"publishedAt":1,
      "channelUrl":"https://www.twitch.tv/blender_org","channelName":"Blender","channelAvatarUrl":"",
      "serviceId":-1,"serviceName":"Twitch","read":false,"video":{"url":"","title":""},
      "live":{"streamId":"9","login":"blender_org","category":"Art"}}
      """#
    let item = try JSONDecoder().decode(LiveNotification.self, from: Data(json.utf8))

    XCTAssertEqual(item.live?.login, "blender_org")
    XCTAssertEqual(item.video.twitchLink, .channel("blender_org"))
    XCTAssertTrue(item.video.isLive)
    XCTAssertEqual(item.video.title, "Sculpting a dragon")
    let request = LiveLocalNotificationPoster.request(for: item)
    XCTAssertEqual(request.content.title, "Blender is live")
    XCTAssertEqual(request.content.body, "Sculpting a dragon · Art")
    XCTAssertEqual(request.content.userInfo["url"] as? String, item.deepLinkURL?.absoluteString)
  }

  private func notification(id: String, createdAt: Int64, read: Bool) throws -> LiveNotification {
    let video = try JSONSerialization.jsonObject(with: JSONEncoder().encode(LiveVideoItemFixture.make()))
    let payload: [String: Any] = [
      "id": id, "read": read, "type": "subscription_new_video", "title": "TypeType uploaded a new video",
      "createdAt": createdAt, "publishedAt": createdAt, "channelUrl": "https://www.youtube.com/@typetype",
      "channelName": "TypeType", "channelAvatarUrl": "https://example.test/avatar.jpg", "video": video,
    ]
    return try JSONDecoder().decode(LiveNotification.self, from: JSONSerialization.data(withJSONObject: payload))
  }
}
