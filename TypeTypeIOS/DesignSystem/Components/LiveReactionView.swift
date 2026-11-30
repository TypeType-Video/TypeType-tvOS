import ImageIO
import SwiftUI
import UIKit

private struct LiveReactionPickerKey: EnvironmentKey {
  static let defaultValue: LiveReactionPicker? = nil
}

extension EnvironmentValues {
  var liveReactions: LiveReactionPicker? {
    get { self[LiveReactionPickerKey.self] }
    set { self[LiveReactionPickerKey.self] = newValue }
  }
}

struct LiveReactionView: View {
  let kind: LiveReactionKind
  var height: CGFloat = 120
  @Environment(\.liveReactions) private var picker
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var name: String?

  var body: some View {
    LiveAnimatedReaction(name: name, animates: !reduceMotion)
      .frame(width: height * 1.3, height: height)
      .accessibilityHidden(true)
      .onAppear {
        if name == nil { name = picker?.pick(kind) ?? kind.names.randomElement() }
      }
  }
}

struct LiveReactionLabel: View {
  let title: LocalizedStringKey
  var kind = LiveReactionKind.error

  init(_ title: LocalizedStringKey, kind: LiveReactionKind = .error) {
    self.title = title
    self.kind = kind
  }

  var body: some View {
    Label { Text(title) } icon: { LiveReactionView(kind: kind) }
  }
}

private struct LiveAnimatedReaction: UIViewRepresentable {
  let name: String?
  let animates: Bool

  func makeUIView(context: Context) -> LiveAnimatedReactionView { LiveAnimatedReactionView(frame: .zero) }

  func updateUIView(_ view: LiveAnimatedReactionView, context: Context) {
    view.show(name: name, animates: animates)
  }
}

// ImageIO decodes one frame at a time: a whole animation decoded up front costs tens of megabytes. Its frame block is not
// documented to run on the main queue, so the stop flag is locked and the image is set on the main queue.
final class LiveAnimatedReactionView: UIImageView {
  private final class Run: @unchecked Sendable {
    private let lock = NSLock()
    private var isStopped = false

    var stopped: Bool {
      get { lock.withLock { isStopped } }
      set { lock.withLock { isStopped = newValue } }
    }
  }

  private var name: String?
  private var animates = true
  private var run: Run?

  override init(frame: CGRect) {
    super.init(frame: frame)
    contentMode = .scaleAspectFit
    setContentHuggingPriority(.defaultLow, for: .horizontal)
    setContentHuggingPriority(.defaultLow, for: .vertical)
    setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    setContentCompressionResistancePriority(.defaultLow, for: .vertical)
  }

  required init?(coder: NSCoder) { nil }

  func show(name: String?, animates: Bool) {
    guard name != self.name || animates != self.animates else { return }
    self.name = name
    self.animates = animates
    restart()
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    if window == nil {
      run?.stopped = true
      run = nil
    } else if run == nil {
      restart()
    }
  }

  private func restart() {
    run?.stopped = true
    run = nil
    guard let name, let url = Bundle.main.url(forResource: name, withExtension: "webp") else {
      image = nil
      return
    }
    guard animates, window != nil else {
      image = Self.firstFrame(url)
      return
    }
    let current = Run()
    run = current
    CGAnimateImageAtURLWithBlock(url as CFURL, nil) { [weak self] _, frame, stop in
      guard !current.stopped else {
        stop.pointee = true
        return
      }
      DispatchQueue.main.async {
        guard let self, !current.stopped else { return }
        self.image = UIImage(cgImage: frame)
      }
    }
  }

  private static func firstFrame(_ url: URL) -> UIImage? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let frame = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else { return nil }
    return UIImage(cgImage: frame)
  }
}
