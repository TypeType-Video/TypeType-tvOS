import SwiftUI

struct TVQueueRequest {
  let title: String
  let videos: [LiveVideoItem]
  var start: LiveVideoItem?
  var shuffle = false
  var more: LivePlaybackQueueSource?
}

struct TVPlaylistPlayButtons: View {
  var isPreparing = false
  let onPlay: () -> Void
  let onShuffle: () -> Void

  var body: some View {
    Button(action: onPlay) { Label("Play all", systemImage: "play.fill") }
      .buttonStyle(.tvPillEmphasized)
    Button(action: onShuffle) { Label("Shuffle", systemImage: "shuffle") }
      .buttonStyle(.tvPill)
      .disabled(isPreparing)
  }
}

extension LivePublicPlaylistViewModel {
  func queue(from video: LiveVideoItem? = nil, hidden: LiveHiddenVideos) -> TVQueueRequest {
    TVQueueRequest(
      title: playlist.title, videos: hidden.visible(videos), start: video, more: queueSource(keeping: hidden.visible)
    )
  }

  func shuffledQueue(hidden: LiveHiddenVideos) async -> TVQueueRequest? {
    guard let videos = await videosForPlayback() else { return nil }
    return TVQueueRequest(title: playlist.title, videos: hidden.visible(videos), shuffle: true)
  }
}

extension TVShellView {
  func play(_ request: TVQueueRequest) {
    let playback = coordinator.dependencies.playbackCoordinator
    playing = playback.startQueue(
      title: request.title, videos: request.videos, startingAt: request.start, shuffle: request.shuffle, more: request.more
    ).map { TVPlayback($0) }
  }
}
