import SwiftUI

struct LivePlayerQualityPicker: View {
  @ObservedObject var controller: LivePlayerController

  var body: some View {
    Picker("Video quality", selection: Binding(
      get: { controller.isAutomaticQuality ? nil : controller.selectedVideoResolution },
      set: controller.selectVideoResolution
    )) {
      Text("Automatic").tag(Int?.none)
      ForEach(LivePlaybackVideoCatalog.resolutionOptions(from: controller.availableVideoSources).reversed()) { source in
        Text(LivePlaybackVideoCatalog.detailLabel(for: source))
          .tag(Optional(source.effectiveHeight))
      }
    }
    .pickerStyle(.inline)
  }
}

// The system controls have no place for a quality choice: it goes next to the title of the page.
struct LivePlayerQualityMenu: View {
  @ObservedObject var controller: LivePlayerController

  var body: some View {
    if !controller.drawsOwnControls, !controller.isLiveStream, !controller.audioOnly,
      controller.availableVideoSources.count > 1 {
      Menu {
        LivePlayerQualityPicker(controller: controller)
      } label: {
        Image(systemName: "slider.horizontal.3")
      }
      .accessibilityLabel(Text("Video quality"))
      .accessibilityValue(Text(verbatim: controller.videoQualityLabel))
      .accessibilityIdentifier("live.player.quality")
    }
  }
}
