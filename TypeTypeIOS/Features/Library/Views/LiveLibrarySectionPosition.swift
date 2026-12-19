import SwiftUI

extension View {
  // A scroll view keeps its offset when its sections move, even if its position is set again. A new one opens on the
  // selected section, but only when its position starts empty: the identity has to wrap the modifier holding it.
  func liveLibrarySectionPosition(
    _ selection: LiveLibrarySection,
    in sections: [LiveLibrarySection],
    anchor: UnitPoint? = nil,
    onScroll: @escaping (LiveLibrarySection) -> Void = { _ in }
  ) -> some View {
    modifier(LiveLibrarySectionPosition(selection: selection, anchor: anchor, onScroll: onScroll))
      .id(sections)
      .transaction(value: sections) { $0.animation = nil }
  }
}

private struct LiveLibrarySectionPosition: ViewModifier {
  let selection: LiveLibrarySection
  let anchor: UnitPoint?
  let onScroll: (LiveLibrarySection) -> Void
  @State private var position: LiveLibrarySection?

  func body(content: Content) -> some View {
    content
      .scrollPosition(id: $position, anchor: anchor)
      .onAppear { position = selection }
      .onChange(of: selection) { _, newValue in
        guard position != newValue else { return }
        withAnimation(.easeInOut(duration: 0.28)) { position = newValue }
      }
      .onChange(of: position) { _, newValue in
        if let newValue { onScroll(newValue) }
      }
  }
}
