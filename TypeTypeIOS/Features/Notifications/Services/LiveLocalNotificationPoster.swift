import Foundation
import UserNotifications

struct LiveLocalNotificationPoster: LiveNotificationPosting {
  var center = UNUserNotificationCenter.current()

  func permission() async -> LiveNotificationPermissionStatus {
    await LiveNotificationPermissionService(center: center).currentStatus()
  }

  func post(_ item: LiveNotification, quietly: Bool) async throws {
    try await center.add(Self.request(for: item, quietly: quietly))
  }

  func setBadge(_ count: Int) async throws {
    try await center.setBadgeCount(count)
  }

  static func request(for item: LiveNotification, quietly: Bool = false) -> UNNotificationRequest {
    let content = UNMutableNotificationContent()
    if let live = item.live {
      content.title = String(localized: "\(item.channelName) is live")
      content.body = [item.title, live.category].filter { !$0.isEmpty }.joined(separator: " · ")
    } else {
      content.title = item.channelName
      content.body = item.video.title.isEmpty ? item.title : item.video.title
    }
    content.threadIdentifier = item.channelURL
    if quietly {
      content.interruptionLevel = .passive
    } else {
      content.sound = .default
    }
    if let url = item.deepLinkURL {
      content.userInfo = ["url": url.absoluteString]
    }
    return UNNotificationRequest(identifier: item.id, content: content, trigger: nil)
  }

  static func presentation(of content: UNNotificationContent) -> UNNotificationPresentationOptions {
    content.interruptionLevel == .passive ? [.list] : [.banner, .list, .sound]
  }
}
