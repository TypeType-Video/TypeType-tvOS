import Foundation

// Plugin media comes as links the instance signed itself: they play as they are, without the account's credentials.
extension LivePlaybackStream {
  private static let pluginMediaPrefix = "/plugins/media/"

  var playsPluginPlaylist: Bool {
    hlsURL.hasPrefix(Self.pluginMediaPrefix)
  }

  var pluginFiles: [LivePlaybackVideoSource] {
    videoStreams.filter {
      $0.url.hasPrefix(Self.pluginMediaPrefix) && !$0.isVideoOnly && $0.mimeType.lowercased().contains("video/mp4")
    }
    .sorted { $0.height < $1.height }
  }

  var pluginAudioFiles: [LivePlaybackAudioSource] {
    audioStreams.filter { $0.url.hasPrefix(Self.pluginMediaPrefix) && $0.isAppleProviderAudio }
  }

  var drawsPluginSubtitles: Bool {
    !playsPluginPlaylist && !pluginFiles.isEmpty && !subtitles.isEmpty
  }
}

extension LivePlaybackVideoSource {
  static func pluginRendition(height: Int) -> LivePlaybackVideoSource {
    LivePlaybackVideoSource(
      url: "", mimeType: "application/x-mpegURL", resolution: "\(height)p", bitrate: nil, codec: nil, isVideoOnly: false,
      itag: -1, width: 0, height: height, fps: 0, contentLength: 0, initStart: 0, initEnd: 0, indexStart: 0, indexEnd: 0,
      deliveryMethod: "hls", manifestURL: nil
    )
  }
}
