import UserNotifications
import XCTest
@testable import TypeTypeIOS

final class LiveLocalNotificationPosterTests: XCTestCase {
  func testAQuietAlertGoesToNotificationCenterOnly() throws {
    let item = try notification(id: "n1", createdAt: 1, read: false)

    let loud = LiveLocalNotificationPoster.request(for: item).content
    let quiet = LiveLocalNotificationPoster.request(for: item, quietly: true).content

    XCTAssertEqual(LiveLocalNotificationPoster.presentation(of: loud), [.banner, .list, .sound])
    XCTAssertEqual(LiveLocalNotificationPoster.presentation(of: quiet), [.list])
    XCTAssertNil(quiet.sound)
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
    let link = try XCTUnwrap((request.content.userInfo["url"] as? String).flatMap(URL.init(string:)))
    guard case let .video(opened)? = LiveMediaLinkResolver.destination(for: link) else {
      return XCTFail("A live alert should open the live.")
    }
    XCTAssertEqual(opened.twitchLink, .channel("blender_org"))
    XCTAssertTrue(opened.isLive)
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
