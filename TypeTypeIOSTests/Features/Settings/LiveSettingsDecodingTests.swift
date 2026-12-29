import XCTest
@testable import TypeTypeIOS

final class LiveSettingsDecodingTests: XCTestCase {
  func testDecodeTreatsMissingSubscriptionLiveStreamFieldAsUnsupported() throws {
    var source = LiveSettings()
    source.hideShorts = true
    var object = try JSONSerialization.jsonObject(
      with: JSONEncoder().encode(source)
    ) as! [String: Any]
    object.removeValue(forKey: "hideSubscriptionLiveStreams")
    let json = try JSONSerialization.data(withJSONObject: object)

    let settings = try JSONDecoder().decode(LiveSettings.self, from: json)

    XCTAssertTrue(settings.hideShorts)
    XCTAssertNil(settings.hideSubscriptionLiveStreams)
  }

  func testDecodePreservesSubscriptionLiveStreamSupport() throws {
    var source = LiveSettings()
    source.hideSubscriptionLiveStreams = true
    let json = try JSONEncoder().encode(source)

    let settings = try JSONDecoder().decode(LiveSettings.self, from: json)

    XCTAssertEqual(settings.hideSubscriptionLiveStreams, true)
  }

  func testMusicOnHomeIsReadAndSentBack() throws {
    for hidden in [true, false] {
      var source = LiveSettings()
      source.hideMusicOnHome = hidden
      let json = try JSONEncoder().encode(source)
      let object = try XCTUnwrap(JSONSerialization.jsonObject(with: json) as? [String: Any])

      XCTAssertEqual(object["hideMusicOnHome"] as? Bool, hidden)
      XCTAssertEqual(try JSONDecoder().decode(LiveSettings.self, from: json).hideMusicOnHome, hidden)
    }
  }

  func testAServerThatDoesNotKnowMusicOnHomeIsNotSentIt() throws {
    let older = try JSONEncoder().encode(LiveSettings())
    let settings = try JSONDecoder().decode(LiveSettings.self, from: older)
    XCTAssertNil(settings.hideMusicOnHome)

    let sent = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(settings)) as? [String: Any])
    XCTAssertNil(sent["hideMusicOnHome"])
  }
}
