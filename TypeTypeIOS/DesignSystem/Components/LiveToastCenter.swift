import SwiftUI
import UIKit

struct LiveToastAction {
  let title: String
  let systemImage: String
  let perform: @MainActor () -> Void
}

struct LiveToast: Equatable, Identifiable {
  enum Tone {
    case success
    case failure
    case info
  }

  let id = UUID()
  let title: String
  var detail: String?
  var tone = Tone.success
  var action: LiveToastAction?

  static func == (lhs: LiveToast, rhs: LiveToast) -> Bool { lhs.id == rhs.id }

  // Long enough to reach the button, longer still with VoiceOver reading the message first.
  @MainActor var duration: TimeInterval {
    if action != nil { return UIAccessibility.isVoiceOverRunning ? 15 : 6 }
    return tone == .failure ? 4 : 2.6
  }

  var systemImage: String {
    switch tone {
    case .success: "checkmark.circle.fill"
    case .failure: "exclamationmark.triangle.fill"
    case .info: "info.circle.fill"
    }
  }
}

@MainActor
final class LiveToastCenter: ObservableObject {
  @Published private(set) var current: LiveToast?
  private var window: LiveToastWindow?
  private var dismissTask: Task<Void, Never>?

  func show(_ toast: LiveToast) {
    installWindowIfNeeded()
    current = toast
    window?.actionFrame = .zero
    window?.isUserInteractionEnabled = toast.action != nil
    AccessibilityNotification.Announcement([toast.title, toast.detail].compactMap { $0 }.joined(separator: ". "))
      .post()
    dismissTask?.cancel()
    dismissTask = Task { [weak self] in
      try? await Task.sleep(for: .seconds(toast.duration))
      guard !Task.isCancelled else { return }
      self?.dismiss()
    }
  }

  func performAction() {
    let action = current?.action
    dismiss()
    action?.perform()
  }

  func actionMoved(to frame: CGRect) {
    window?.actionFrame = frame
  }

  private func dismiss() {
    dismissTask?.cancel()
    current = nil
    window?.isUserInteractionEnabled = false
  }

  func show(_ title: String, detail: String? = nil, tone: LiveToast.Tone = .success) {
    show(LiveToast(title: title, detail: detail, tone: tone))
  }

  private func installWindowIfNeeded() {
    guard window == nil,
      let scene = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene })
        .first(where: { $0.activationState == .foregroundActive })
    else { return }
    let window = LiveToastWindow(windowScene: scene)
    window.windowLevel = .alert + 1
    window.isUserInteractionEnabled = false
    let host = UIHostingController(rootView: LiveToastHost(center: self))
    host.view.backgroundColor = .clear
    window.rootViewController = host
    window.isHidden = false
    self.window = window
  }
}

// The window covers the whole screen: only the toast's button may take a touch, the app below keeps the others.
final class LiveToastWindow: UIWindow {
  var actionFrame = CGRect.zero

  override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
    actionFrame.contains(point)
  }
}

private struct LiveToastCenterKey: EnvironmentKey {
  static let defaultValue: LiveToastCenter? = nil
}

extension EnvironmentValues {
  var liveToasts: LiveToastCenter? {
    get { self[LiveToastCenterKey.self] }
    set { self[LiveToastCenterKey.self] = newValue }
  }
}
