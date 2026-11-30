import SwiftUI

struct LiveRemoteProblemBanner: View {
  let problem: LiveRemoteFailure
  let onDismiss: () -> Void

  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: problem == .offline ? "tv.slash" : "exclamationmark.triangle")
      Text(message).font(.footnote)
      Spacer(minLength: 0)
      Button(action: onDismiss) { Image(systemName: "xmark") }.accessibilityLabel(Text("Dismiss"))
    }
    .padding(12)
    .background(Color.orange.opacity(0.16), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    .accessibilityElement(children: .combine)
  }

  private var message: LocalizedStringKey {
    switch problem {
    case .offline: "The TV is not connected any more. Open TypeType on it and try again."
    case .tooFast: "Too many presses in a second: the TV skipped some."
    case .unsupported: "This instance has no phone remote."
    case .refused: "The TV did not take this command."
    }
  }
}
