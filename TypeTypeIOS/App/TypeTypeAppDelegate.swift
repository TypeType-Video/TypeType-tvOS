import UIKit
import UserNotifications

final class TypeTypeAppDelegate: NSObject, UIApplicationDelegate {
  private let orientationLock = LiveOrientationLock()
  private let backgroundRefresh = LiveBackgroundRefreshCoordinator()
  private let crashReports = LiveCrashReportArchive()
  private(set) lazy var dependencies = AppDependencies.live(
    platform: LivePlatformServices(orientationLock: orientationLock, backgroundRefresh: backgroundRefresh),
    crashReports: crashReports
  )
  private lazy var crashReporter = LiveCrashReporter(archive: crashReports)

  private var showsDemo: Bool {
    #if DEBUG
    MockAppConfiguration.isEnabled
    #else
    false
    #endif
  }

  func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    // Background tasks must be registered before launch finishes.
    backgroundRefresh.registerIfNeeded()
    // The refresh can start before any window exists: it must not wait for a view to build the dependencies.
    if !showsDemo {
      backgroundRefresh.configure(dependencies: dependencies)
    }
    crashReporter.start()
    UNUserNotificationCenter.current().delegate = self
    return true
  }

  func application(
    _ application: UIApplication,
    supportedInterfaceOrientationsFor window: UIWindow?
  ) -> UIInterfaceOrientationMask {
    orientationLock.mask
  }
}

extension TypeTypeAppDelegate: UNUserNotificationCenterDelegate {
  // Opened as an incoming link, so a tap goes through the same routing as a TypeType link from another app.
  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse
  ) async {
    guard let value = response.notification.request.content.userInfo["url"] as? String,
      let url = URL(string: value)
    else { return }
    await MainActor.run { UIApplication.shared.open(url, options: [:], completionHandler: nil) }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification
  ) async -> UNNotificationPresentationOptions {
    LiveLocalNotificationPoster.presentation(of: notification.request.content)
  }
}
