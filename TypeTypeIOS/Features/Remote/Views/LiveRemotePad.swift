import SwiftUI

enum LiveRemotePadStyle: String, CaseIterable {
  case buttons, touch
}

struct LiveRemotePad: View {
  @Environment(\.themePalette) private var palette
  let style: LiveRemotePadStyle
  let onKey: (LiveRemoteKey) -> Void

  var body: some View {
    switch style {
    case .buttons: directional
    case .touch: LiveRemoteTouchpad(onKey: onKey)
    }
  }

  private var directional: some View {
    ZStack {
      Circle().fill(palette.rowBackground)
      Circle().strokeBorder(Color.primary.opacity(0.08))
      VStack(spacing: 0) {
        arrow(.up, "chevron.up")
        HStack(spacing: 0) {
          arrow(.left, "chevron.left")
          Button { onKey(.ok) } label: {
            Text("OK")
              .font(.title3.weight(.bold))
              .frame(width: 92, height: 92)
              .background(Color.accentColor.opacity(0.16), in: Circle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel(Text("Select"))
          .accessibilityIdentifier("live.remote.key.ok")
          arrow(.right, "chevron.right")
        }
        arrow(.down, "chevron.down")
      }
    }
    .frame(width: 260, height: 260)
  }

  private func arrow(_ key: LiveRemoteKey, _ symbol: String) -> some View {
    Button { onKey(key) } label: {
      Image(systemName: symbol)
        .font(.title2.weight(.semibold))
        .frame(width: 76, height: 76)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Self.label(key))
    .accessibilityIdentifier("live.remote.key.\(key.rawValue)")
  }

  static func label(_ key: LiveRemoteKey) -> Text {
    switch key {
    case .up: Text("Up")
    case .down: Text("Down")
    case .left: Text("Left")
    case .right: Text("Right")
    case .ok: Text("Select")
    case .back: Text("Back")
    case .home: Text("Home")
    case .volumeUp: Text("Volume up")
    case .volumeDown: Text("Volume down")
    case .mute: Text("Mute")
    }
  }
}

// Swipes move one step per 70 points, like the Siri Remote's surface; a short touch selects.
private struct LiveRemoteTouchpad: View {
  @Environment(\.themePalette) private var palette
  let onKey: (LiveRemoteKey) -> Void
  @State private var consumed = CGSize.zero
  @State private var moved = false
  private static let step: CGFloat = 70

  var body: some View {
    RoundedRectangle(cornerRadius: 28, style: .continuous)
      .fill(palette.rowBackground)
      .overlay {
        VStack(spacing: 8) {
          Image(systemName: "hand.draw").font(.title2)
          Text("Swipe to move, tap to select").font(.footnote)
        }
        .foregroundStyle(.secondary)
      }
      .frame(height: 260)
      .contentShape(Rectangle())
      .gesture(
        DragGesture(minimumDistance: 0)
          .onChanged { value in step(value.translation) }
          .onEnded { _ in
            if !moved { onKey(.ok) }
            consumed = .zero
            moved = false
          }
      )
      .accessibilityElement()
      .accessibilityLabel(Text("Touch surface"))
      .accessibilityHint(Text("Swipe to move on the TV, tap to select."))
      .accessibilityAddTraits(.allowsDirectInteraction)
      .accessibilityIdentifier("live.remote.touchpad")
  }

  private func step(_ translation: CGSize) {
    let dx = translation.width - consumed.width
    let dy = translation.height - consumed.height
    if abs(dx) >= Self.step, abs(dx) >= abs(dy) {
      onKey(dx > 0 ? .right : .left)
      consumed.width += dx > 0 ? Self.step : -Self.step
      moved = true
    } else if abs(dy) >= Self.step {
      onKey(dy > 0 ? .down : .up)
      consumed.height += dy > 0 ? Self.step : -Self.step
      moved = true
    } else if abs(translation.width) > 12 || abs(translation.height) > 12 {
      moved = true
    }
  }
}
