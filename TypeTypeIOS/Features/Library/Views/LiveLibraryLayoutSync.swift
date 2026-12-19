import SwiftUI

struct LiveLibraryLayoutSync: ViewModifier {
  @ObservedObject var layout: LiveLibraryLayoutStore
  @Binding var section: LiveLibrarySection
  let showsLibrary: Bool
  @Environment(\.scenePhase) private var scenePhase
  @State private var didStart = false
  @State private var didOpenLibrary = false

  func body(content: Content) -> some View {
    content
      .environmentObject(layout)
      .onAppear {
        guard !didStart else { return }
        didStart = true
        didOpenLibrary = showsLibrary
        section = layout.visibleSections.first ?? section
      }
      .task(id: scenePhase == .active) {
        if scenePhase == .active { await layout.refresh() }
      }
      .onChange(of: showsLibrary) { _, shown in
        if shown { didOpenLibrary = true }
      }
      .onChange(of: layout.visibleSections) { _, visible in
        // A new order must not pull the viewer away from the section on screen; before the first visit it may.
        section = didOpenLibrary ? layout.opening(section) : visible.first ?? section
      }
  }
}
