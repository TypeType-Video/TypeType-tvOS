import SwiftUI

struct TVTwitchLanguageButton: View {
  @AppStorage(LiveTwitchLanguages.storageKey) private var stored = ""
  @State private var picking = false

  static func emptyText(_ languages: String) -> LocalizedStringKey {
    LiveTwitchLanguages.chosen(languages).isEmpty ? "No live right now." : "No live in these languages right now."
  }

  var body: some View {
    Button { picking = true } label: {
      Label { Text(verbatim: LiveTwitchLanguages.summary(stored)) } icon: { Image(systemName: "globe") }
    }
    .buttonStyle(.tvPill)
    .accessibilityLabel(Text("Live languages"))
    .accessibilityValue(Text(verbatim: LiveTwitchLanguages.summary(stored)))
    .accessibilityIdentifier("tv.twitch.languages")
    .fullScreenCover(isPresented: $picking) { TVTwitchLanguageSheet() }
  }
}

private struct TVTwitchLanguageSheet: View {
  @AppStorage(LiveTwitchLanguages.storageKey) private var stored = ""
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    let chosen = Set(LiveTwitchLanguages.chosen(stored))
    ScrollView {
      VStack(alignment: .leading, spacing: 40) {
        Text("Live languages").font(TVType.headline).foregroundStyle(TVPalette.textHigh)
        Text("Lives on the Live tab, in categories and in tags are limited to the chosen languages.")
          .font(TVType.body)
          .foregroundStyle(TVPalette.textMid)
        HStack(spacing: 32) {
          choice(Text("All languages"), checked: chosen.isEmpty) { stored = "" }
          Button("Done") { dismiss() }.buttonStyle(.tvPill)
        }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 32), count: 4), alignment: .leading, spacing: 32) {
          ForEach(LiveTwitchLanguages.sortedCodes(), id: \.self) { code in
            choice(Text(verbatim: LiveTwitchLanguages.label(code)), checked: chosen.contains(code)) {
              stored = LiveTwitchLanguages.toggling(code, in: stored)
            }
          }
        }
      }
      .padding(.horizontal, TVDimens.safeStart)
      .padding(.vertical, 80)
    }
    .background(TVPalette.ink.ignoresSafeArea())
  }

  private func choice(_ title: Text, checked: Bool, action: @escaping () -> Void) -> some View {
    Button(action: action) {
      Label { title.lineLimit(1).minimumScaleFactor(0.7) } icon: { Image(systemName: checked ? "checkmark.circle.fill" : "circle") }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .buttonStyle(checked ? .tvPillEmphasized : .tvPill)
    .accessibilityAddTraits(checked ? .isSelected : [])
  }
}
