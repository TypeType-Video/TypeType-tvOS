import SwiftUI

struct LiveLibraryLayoutSheet: View {
  let detents: Set<PresentationDetent>
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      LiveLibraryLayoutEditor()
        .toolbar {
          ToolbarItem(placement: .confirmationAction) {
            Button("Done") { dismiss() }
          }
        }
    }
    .presentationDetents(detents)
    .presentationDragIndicator(.visible)
  }
}

struct LiveLibraryLayoutEditor: View {
  @EnvironmentObject private var layout: LiveLibraryLayoutStore

  var body: some View {
    List {
      LiveSection {
        ForEach(layout.rows) { row in
          LiveLibraryLayoutRowView(row: row)
        }
        .onMove(perform: layout.move)
      } footer: {
        Text("Drag to reorder. At least one section stays visible.")
      }
      LiveSection {
        Button("Reset to default") {
          withAnimation { layout.reset() }
        }
        .disabled(layout.isDefault)
        .accessibilityIdentifier("live.library.layout.reset")
      }
    }
    .environment(\.editMode, .constant(.active))
    .liveGroupedList()
    .navigationTitle("Library sections")
    .navigationBarTitleDisplayMode(.inline)
    .accessibilityIdentifier("live.library.layout")
  }
}

private struct LiveLibraryLayoutRowView: View {
  @EnvironmentObject private var layout: LiveLibraryLayoutStore
  @Environment(\.themePalette) private var palette
  let row: LiveLibraryLayoutRow

  var body: some View {
    Toggle(isOn: isVisible) {
      Label {
        Text(row.section.title)
      } icon: {
        Image(systemName: row.section.systemImage)
          .foregroundStyle(palette.accent)
      }
      .opacity(row.isVisible ? 1 : 0.45)
    }
    .tint(palette.accent)
    .disabled(!layout.rows.canToggle(row.section))
    .accessibilityHint("Shows or hides this section in the Library.")
    .accessibilityActions {
      if layout.rows.first != row {
        Button("Move up") { layout.move(row.section, by: -1) }
      }
      if layout.rows.last != row {
        Button("Move down") { layout.move(row.section, by: 1) }
      }
    }
    .accessibilityIdentifier("live.library.layout.\(row.section.layoutID)")
  }

  private var isVisible: Binding<Bool> {
    Binding(
      get: { row.isVisible },
      set: { _ in withAnimation { layout.toggle(row.section) } }
    )
  }
}
