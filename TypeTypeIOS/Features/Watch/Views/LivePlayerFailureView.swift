import SwiftUI
import UIKit

struct LivePlayerFailureView: View {
  @ObservedObject var controller: LivePlayerController
  @ObservedObject var coordinator: LivePlaybackCoordinator
  let dependencies: AppDependencies
  let message: String
  @State private var connectsYouTube = false

  var body: some View {
    let block = controller.videoBlock
    VStack(spacing: 10) {
      LiveReactionView(kind: isMembersOnly ? .membersOnly : .error, height: block == nil ? 88 : 52)
      Text(message)
        .font(.footnote)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
      if let remaining = coordinator.autoplayCountdownRemaining {
        Text("Next video in \(remaining)s").font(.footnote.weight(.semibold)).monospacedDigit()
        HStack(spacing: 10) {
          Button("Play now") { coordinator.skipAutoplayCountdown() }.liveProminentButton()
          Button("Cancel") { coordinator.cancelAutoplayCountdown() }.buttonStyle(.bordered)
        }
      } else {
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 10) { actions(block) }
          VStack(spacing: 8) { actions(block) }
        }
      }
    }
    .foregroundStyle(.white)
    .padding(18)
    .background(.black.opacity(0.82))
    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    .padding(12)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier("live.player.failure")
    .sheet(isPresented: $connectsYouTube) { accounts }
  }

  private var isMembersOnly: Bool {
    controller.video.requiresMembership || controller.videoBlock?.reason == .membersOnly
  }

  @ViewBuilder
  private func actions(_ block: LiveVideoBlock?) -> some View {
    let connects = block?.needsYouTubeAccount == true && dependencies.linkedAccountsService != nil
    if connects {
      Button("Connect YouTube") { connectsYouTube = true }.liveProminentButton()
    }
    if let url = block?.youtubeURL {
      if connects {
        watchButton(url).buttonStyle(.bordered)
      } else {
        watchButton(url).liveProminentButton()
      }
    }
    if block?.offersRetry ?? true {
      if block?.youtubeURL == nil {
        Button("Try again", action: controller.retry).liveProminentButton()
      } else {
        Button("Try again", action: controller.retry).buttonStyle(.bordered)
      }
    }
  }

  private func watchButton(_ url: URL) -> some View {
    Button("Watch on YouTube") { UIApplication.shared.open(url) }
      .accessibilityHint("Opens the video outside TypeType.")
      .accessibilityIdentifier("live.player.watch-on-youtube")
  }

  @ViewBuilder
  private var accounts: some View {
    if let youtube = dependencies.youtubeSessionService, let linked = dependencies.linkedAccountsService {
      NavigationStack {
        LiveLinkedAccountsView(youtube: youtube, service: linked)
          .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Done") { connectsYouTube = false } }
          }
      }
    }
  }
}
