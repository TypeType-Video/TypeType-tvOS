import SwiftUI

struct LiveToastHost: View {
  @ObservedObject var center: LiveToastCenter
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    VStack {
      Spacer()
      if let toast = center.current {
        Group {
          if let action = toast.action { button(action) } else { card(toast) }
        }
        .id(toast.id)
        .transition(.liveBanner(reduceMotion: reduceMotion))
      }
    }
    .padding(.horizontal, 16)
    .padding(.bottom, 96)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .animation(.smooth(duration: 0.3), value: center.current)
    .accessibilityHidden(center.current?.action == nil)
  }

  private func button(_ action: LiveToastAction) -> some View {
    Button { center.performAction() } label: {
      Label(action.title, systemImage: action.systemImage)
        .font(.callout.weight(.semibold))
        .padding(.horizontal, 20)
        .frame(minHeight: 44)
        .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .foregroundStyle(.primary)
    .modifier(LiveToastSurface())
    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { center.actionMoved(to: $0) }
    .accessibilityIdentifier("live.toast.action")
  }

  private func card(_ toast: LiveToast) -> some View {
    HStack(spacing: 12) {
      Image(systemName: toast.systemImage)
        .font(.title3.weight(.semibold))
        .foregroundStyle(toast.tone == .failure ? Color.orange : Color.green)
      VStack(alignment: .leading, spacing: 2) {
        Text(toast.title)
          .font(.callout.weight(.semibold))
        if let detail = toast.detail {
          Text(detail)
            .font(.footnote)
            .foregroundStyle(.secondary)
        }
      }
    }
    .padding(.horizontal, 20)
    .padding(.vertical, 14)
    .modifier(LiveToastSurface())
  }
}

private struct LiveToastSurface: ViewModifier {
  func body(content: Content) -> some View {
    if #available(iOS 26.0, *) {
      content.glassEffect(.regular, in: .capsule)
    } else {
      content.background(.regularMaterial, in: Capsule())
    }
  }
}
