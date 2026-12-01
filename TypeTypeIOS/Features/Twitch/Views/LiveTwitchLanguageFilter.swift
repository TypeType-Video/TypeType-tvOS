import SwiftUI

struct LiveTwitchLanguageButton: View {
  @AppStorage(LiveTwitchLanguages.storageKey) private var stored = ""
  @State private var picking = false
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass

  var body: some View {
    let chosen = LiveTwitchLanguages.chosen(stored)
    Button { picking = true } label: {
      HStack(spacing: 4) {
        Image(systemName: "globe")
        if chosen.count == 1, let code = chosen.first {
          Text(verbatim: code == "OTHER" ? "+" : code.replacingOccurrences(of: "_", with: "-")).font(.caption.weight(.bold))
        } else if chosen.count > 1 {
          Text(verbatim: "\(chosen.count)").font(.caption.weight(.bold))
        }
      }
    }
    .accessibilityLabel(Text("Live languages"))
    .accessibilityValue(Text(verbatim: LiveTwitchLanguages.summary(stored)))
    .accessibilityHint(Text("Chooses the languages of the lives shown."))
    .accessibilityIdentifier("live.twitch.languages")
    .sheet(isPresented: $picking) { LiveTwitchLanguageSheet(opensLarge: horizontalSizeClass == .regular) }
  }
}

private struct LiveTwitchLanguageSheet: View {
  @AppStorage(LiveTwitchLanguages.storageKey) private var stored = ""
  @Environment(\.dismiss) private var dismiss
  let opensLarge: Bool

  var body: some View {
    let chosen = Set(LiveTwitchLanguages.chosen(stored))
    NavigationStack {
      List {
        LiveSection {
          row(Text("All languages"), checked: chosen.isEmpty) { stored = "" }
        } footer: {
          Text("Lives on the Live tab, in categories and in tags are limited to the chosen languages.")
        }
        LiveSection {
          ForEach(LiveTwitchLanguages.sortedCodes(), id: \.self) { code in
            row(Text(verbatim: LiveTwitchLanguages.label(code)), checked: chosen.contains(code)) {
              stored = LiveTwitchLanguages.toggling(code, in: stored)
            }
          }
        }
      }
      .liveGroupedList()
      .navigationTitle("Live languages")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
      }
    }
    .presentationDetents(opensLarge ? [.large] : [.medium, .large])
    .presentationDragIndicator(.visible)
  }

  private func row(_ title: Text, checked: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack {
        title.foregroundStyle(.primary)
        Spacer()
        if checked { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.accentColor) }
      }
      .contentShape(Rectangle())
    }
    .tint(.primary)
    .accessibilityAddTraits(checked ? .isSelected : [])
  }
}
