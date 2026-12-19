#if os(tvOS)
import AVFoundation
import AVKit
import UIKit

// Puts the TV in the range and the refresh rate of the video, only when the viewer lets content do so.
@MainActor
enum LiveDisplayMode {
  static var showsHDR: Bool {
    guard AVPlayer.eligibleForHDRPlayback else { return false }
    return manager?.isDisplayCriteriaMatchingEnabled == true || UIScreen.main.potentialEDRHeadroom > 1
  }

  // Returns once the TV has switched: pictures shown meanwhile would be lost behind its black screen. Some TVs never
  // say they are done, hence the limit.
  static func match(_ format: CMFormatDescription, rate: Double) async {
    guard let manager, manager.isDisplayCriteriaMatchingEnabled, rate > 0 else { return }
    manager.preferredDisplayCriteria = AVDisplayCriteria(refreshRate: Float(rate), formatDescription: format)
    let start = ContinuousClock.now
    guard (try? await Task.sleep(for: .milliseconds(150))) != nil else { return }
    while manager.isDisplayModeSwitchInProgress, ContinuousClock.now - start < .seconds(5) {
      guard (try? await Task.sleep(for: .milliseconds(50))) != nil else { return }
    }
    let waited = (ContinuousClock.now - start).components.seconds
    AppLogger.playback.notice("display asked for \(rate) Hz, waited \(waited) s")
  }

  static func reset() {
    guard let manager, manager.preferredDisplayCriteria != nil else { return }
    manager.preferredDisplayCriteria = nil
  }

  private static var manager: AVDisplayManager? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    return (scenes.compactMap(\.keyWindow).first ?? scenes.flatMap(\.windows).first)?.avDisplayManager
  }
}
#endif
