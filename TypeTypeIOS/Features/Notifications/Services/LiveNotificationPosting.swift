import Foundation

protocol LiveNotificationPosting {
  func permission() async -> LiveNotificationPermissionStatus
  func post(_ item: LiveNotification, quietly: Bool) async throws
  func setBadge(_ count: Int) async throws
}
