import SwiftUI
import UIKit

@MainActor
final class TVIdleWatch: NSObject, ObservableObject, UIGestureRecognizerDelegate {
  private var recognizer: UITapGestureRecognizer?
  private var lastActivity = ContinuousClock.now

  var idleTime: Duration { ContinuousClock.now - lastActivity }

  func install() {
    guard recognizer == nil,
      let window = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene })
        .flatMap(\.windows)
        .first(where: \.isKeyWindow)
    else { return }
    let recognizer = UITapGestureRecognizer()
    recognizer.allowedPressTypes = UIPress.PressType.allTypes.map { NSNumber(value: $0.rawValue) }
    recognizer.cancelsTouchesInView = false
    recognizer.delegate = self
    window.addGestureRecognizer(recognizer)
    self.recognizer = recognizer
  }

  func touch() {
    lastActivity = .now
  }

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive press: UIPress) -> Bool {
    touch()
    return false
  }

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
    self.touch()
    return false
  }
}

private extension UIPress.PressType {
  static let allTypes: [UIPress.PressType] = [
    .upArrow, .downArrow, .leftArrow, .rightArrow, .select, .menu, .playPause, .pageUp, .pageDown,
  ]
}
