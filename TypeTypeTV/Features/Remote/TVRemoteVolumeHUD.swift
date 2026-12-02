import SwiftUI

struct TVRemoteVolumeHUD: View {
  @ObservedObject var remote: TVRemoteReceiver
  @State private var flash = 0
  @State private var shown = false

  var body: some View {
    VStack {
      if shown {
        HStack(spacing: 28) {
          Image(systemName: icon)
            .font(.system(size: 38, weight: .semibold))
            .frame(width: 56)
          HStack(spacing: 8) {
            ForEach(1...TVRemoteReceiver.volumeSteps, id: \.self) { step in
              Capsule()
                .fill(step <= remote.volumeStep ? Color.white : Color.white.opacity(0.25))
                .frame(width: 16, height: 34)
            }
          }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 40)
        .padding(.vertical, 26)
        .background(.ultraThinMaterial, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Volume"))
        .accessibilityValue(Text(Double(remote.volumeStep) / Double(TVRemoteReceiver.volumeSteps), format: .percent))
        .transition(.opacity)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .padding(.top, 80)
    .allowsHitTesting(false)
    .animation(.easeOut(duration: 0.2), value: shown)
    .onChange(of: remote.volumeChanges) { _, _ in flash += 1 }
    .task(id: flash) {
      guard flash > 0 else { return }
      shown = true
      guard (try? await Task.sleep(for: .seconds(2))) != nil else { return }
      shown = false
    }
  }

  private var icon: String {
    switch remote.volumeStep {
    case 0: "speaker.slash.fill"
    case 1...4: "speaker.wave.1.fill"
    default: "speaker.wave.3.fill"
    }
  }
}
