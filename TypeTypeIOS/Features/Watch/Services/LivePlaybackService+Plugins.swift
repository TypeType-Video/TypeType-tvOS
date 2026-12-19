import Foundation

extension LivePlaybackService {
  static let pluginStreamPath = "/streams/plugin"
  private static let defaultPluginHeight = "1080p"

  // An instance from before plugins answers 404, 405 or 501 here and still reads these links on the generic route.
  func pluginStream(for videoURL: String) async throws -> LivePlaybackStream {
    do {
      return try await requestStream(path: Self.pluginStreamPath, videoURL: videoURL)
    } catch let NetworkError.statusCode(status, _, _) where [404, 405, 501].contains(status) {
      return try await requestStream(path: "/streams", videoURL: videoURL)
    }
  }

  func preparePlugin(
    stream: LivePlaybackStream,
    preferences: LivePlaybackPreferences
  ) -> LivePlaybackPreparation? {
    let audio = stream.pluginAudioFiles.first
    if let audio, preferences.audioOnly || (!stream.playsPluginPlaylist && stream.allVideoSources.isEmpty),
      let url = pluginMediaURL(audio.url) {
      return pluginPreparation(stream, url: url, video: nil, audioOnly: true)
    }
    if stream.playsPluginPlaylist, let url = pluginMediaURL(stream.hlsURL) {
      return pluginPreparation(stream, url: url, video: nil, audioOnly: preferences.audioOnly)
    }
    let quality = preferences.quality.first?.isNumber == true ? preferences.quality : Self.defaultPluginHeight
    guard let file = selectVideo(
      from: stream.pluginFiles,
      quality: quality,
      requestedItag: nil,
      requestedSourceID: preferences.videoSourceID,
      automaticLimit: preferences.automaticLimit
    ), let url = pluginMediaURL(file.url) else { return nil }
    return pluginPreparation(stream, url: url, video: file, audioOnly: preferences.audioOnly)
  }

  func pluginMediaURL(_ path: String) -> URL? {
    guard path.hasPrefix("/"), let base = serverURLProvider()?.absoluteString else { return nil }
    return URL(string: (base.hasSuffix("/") ? String(base.dropLast()) : base) + path)
  }

  // Subtitles come as separate files: only the local playlist can add them to the player's own menu.
  private func pluginPreparation(
    _ stream: LivePlaybackStream,
    url: URL,
    video: LivePlaybackVideoSource?,
    audioOnly: Bool
  ) -> LivePlaybackPreparation {
    let addsSubtitles = stream.playsPluginPlaylist && !audioOnly && !stream.isLive && !stream.subtitles.isEmpty
    return LivePlaybackPreparation(
      stream: stream,
      assetURL: addsSubtitles ? authenticatedAssetURL(for: url) : url,
      usesAuthenticatedLoader: addsSubtitles,
      video: video,
      audio: nil,
      providerPlayback: nil,
      subtitles: stream.subtitles,
      resumeTime: stream.isLive ? 0 : TimeInterval(max(stream.startPosition, 0)),
      isSABR: false,
      audioOnly: audioOnly
    )
  }
}
