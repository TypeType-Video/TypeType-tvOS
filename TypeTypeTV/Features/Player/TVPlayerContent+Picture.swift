import SwiftUI

extension TVPlayerContent {
  var picture: some View {
    ZStack {
      TVPlayerVideoSurface(controller: controller)
      if controller.supportsBulletComments, controller.bulletCommentsEnabled {
        LiveDanmakuOverlay(controller: controller).allowsHitTesting(false).ignoresSafeArea()
      }
      VStack(alignment: .trailing, spacing: 20) {
        if session.statsShown { TVPlaybackStats(controller: controller) }
        if session.panel == nil { TVSponsorLabel(controller: controller, controlsVisible: session.controlsVisible) }
      }
      .padding(.trailing, TVDimens.safeStart).padding(.top, session.controlsVisible ? 240 : 80)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
      .allowsHitTesting(false)
      if controller.audioOnly { TVAudioOnlyPoster(video: controller.video).transition(.opacity) }
      TVCaptionOverlay(controller: controller, subtitles: controller.nativeSubtitles, raised: session.controlsVisible)
    }
    .padding(.trailing, chatInset)
  }

  var chatAvailable: Bool {
    if twitchChat.isAvailable { return true }
    return hasChatService && session.isLive && LiveChatSupport.supports(videoURL: controller.video.url)
  }

  var chatVisible: Bool {
    chatAvailable && session.chatShown && (twitchChat.isAvailable || chat.buffer.status != .ended)
  }

  var chatLayout: TVChatLayout { TVChatLayout(rawValue: chatLayoutValue) ?? .over }

  var chatDensity: TVChatDensity { TVChatDensity(rawValue: chatDensityValue) ?? .medium }

  var chatDimmed: Bool { session.controlsVisible || session.panel != nil }

  var chatInset: CGFloat { chatVisible && chatLayout == .beside ? chatLayout.width : 0 }
}
