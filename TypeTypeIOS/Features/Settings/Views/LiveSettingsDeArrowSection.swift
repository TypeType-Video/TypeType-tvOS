import SwiftUI

struct LiveSettingsDeArrowSection: View {
  @Binding var settings: LiveSettings

  var body: some View {
    LiveSection {
      LiveSettingToggle(
        "Enable DeArrow",
        help: "Community-written titles and representative thumbnails for YouTube videos.",
        isOn: $settings.deArrowEnabled
      )
      LiveOptionMenu(
        "Titles",
        selection: $settings.deArrowTitleMode,
        options: [("dearrow", "DeArrow"), ("original", "Original")],
        help: "The title shown for YouTube videos.",
        disabledReason: deArrowReason
      )
      LiveOptionMenu(
        "Thumbnails",
        selection: $settings.deArrowThumbnailMode,
        options: [
          ("dearrow_or_random", "DeArrow or random"),
          ("dearrow", "DeArrow"),
          ("random", "Random"),
          ("original", "Original"),
        ],
        help: "The image shown for YouTube videos.",
        disabledReason: deArrowReason
      )
      LiveOptionMenu(
        "Trust",
        selection: $settings.deArrowTrustMode,
        options: [("accepted", "Accepted"), ("locked", "Locked entries only")],
        help: "Which community entries are used.",
        disabledReason: deArrowReason
      )
    } header: {
      Text("DeArrow").liveSectionHeader()
    }
  }

  private var deArrowReason: LocalizedStringKey? {
    settings.deArrowEnabled ? nil : "Turn on DeArrow to use this."
  }
}
