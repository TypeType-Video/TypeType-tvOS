import Foundation

struct LivePlatformServices {
  let orientationLock: LiveOrientationLock
  let backgroundRefresh: LiveBackgroundRefreshCoordinator
  var notificationPoster: LiveNotificationPosting? = LiveLocalNotificationPoster()
}
