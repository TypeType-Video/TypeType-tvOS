import SwiftUI

struct TVScreensaverRows: View {
  @Binding var picker: TVPickerRequest?
  var rowFocus: FocusState<String?>.Binding
  @AppStorage(TVScreensaver.minutesKey) private var minutes = TVScreensaver.defaultMinutes
  @AppStorage(TVScreensaver.styleKey) private var style = TVScreensaverStyle.clock
  @AppStorage(TVScreensaver.dimKey) private var dim = 0
  @Environment(\.tvStartScreensaver) private var start

  var body: some View {
    row("clock", "Start after", "Time without using the remote, outside the player. The Apple TV screensaver still starts at its own time.",
        TVScreensaver.minutes.map { TVChoice(id: String($0), label: Self.minutes($0)) }, String(minutes)) {
      minutes = Int($0) ?? minutes
    }
    row("sparkles", "Style", "What the screen shows while it waits.",
        TVScreensaverStyle.allCases.map { TVChoice(id: $0.rawValue, label: $0.title) }, style.rawValue) {
      style = TVScreensaverStyle(rawValue: $0) ?? style
    }
    row("moon.fill", "Darken", "How dark the screensaver is. Black turns the picture off.",
        TVScreensaver.dims.map { TVChoice(id: String($0), label: Self.dim($0)) }, String(dim)) {
      dim = Int($0) ?? dim
    }
    TVSettingRow(systemImage: "play.fill", title: "Start now", summary: "Shows the screensaver as it is set here. Any button wakes it.", action: start)
      .focused(rowFocus, equals: "play.fill")
  }

  private func row(
    _ systemImage: String, _ title: LocalizedStringKey, _ summary: LocalizedStringKey, _ choices: [TVChoice], _ selected: String,
    apply: @escaping (String) -> Void
  ) -> some View {
    TVSettingRow(systemImage: systemImage, title: title, summary: summary, trailing: .value(choices.first { $0.id == selected }?.label ?? selected)) {
      picker = TVPickerRequest(origin: systemImage, title: title, summary: summary, choices: choices, selected: selected, apply: apply)
    }
    .focused(rowFocus, equals: systemImage)
  }

  private static func minutes(_ value: Int) -> String {
    value == 0 ? String(localized: "Never") : String(localized: "\(value) minutes")
  }

  private static func dim(_ value: Int) -> String {
    switch value {
    case 0: String(localized: "Not darkened")
    case 100: String(localized: "Black")
    default: (Double(value) / 100).formatted(.percent)
    }
  }
}
