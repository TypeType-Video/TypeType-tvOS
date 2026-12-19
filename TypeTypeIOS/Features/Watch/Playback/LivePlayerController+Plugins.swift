import AVFoundation
import Foundation

extension LivePlayerController {
  func followPluginPlaylist(_ asset: AVAsset, item: AVPlayerItem) {
    guard let stream = preparation?.stream, stream.playsPluginPlaylist, preparation?.audioOnly != true,
      let asset = asset as? AVURLAsset
    else {
      if !pluginRenditions.isEmpty { pluginRenditions = [] }
      return
    }
    if let side = pluginSideLimit {
      item.preferredMaximumResolution = CGSize(width: side, height: side)
    }
    Task { [weak self, weak item] in
      guard let variants = try? await asset.load(.variants), let self, let item, player.currentItem === item else { return }
      let sizes = variants.compactMap { $0.videoAttributes?.presentationSize }.filter { $0.width > 0 && $0.height > 0 }
      pluginRenditionSides = Dictionary(
        sizes.map { (Int(min($0.width, $0.height)), Int(max($0.width, $0.height))) }, uniquingKeysWith: max
      )
      let renditions = pluginRenditionSides.keys.sorted().map(LivePlaybackVideoSource.pluginRendition(height:))
      if pluginRenditions != renditions { pluginRenditions = renditions }
    }
  }

  // A square limit fits landscape and portrait alike: it bounds the long side.
  private var pluginSideLimit: Int? {
    if let chosen = selectedVideoResolution { return pluginRenditionSides[chosen] }
    guard let height = Int(settings.defaultQuality.prefix { $0.isNumber }) else { return nil }
    return Int((Double(height) * 16 / 9).rounded(.up))
  }

  // Where the app draws the subtitles itself: its own player, and plugin files, which carry none.
  var drawnSubtitleTime: TimeInterval? {
    if let nativePlayback { return nativePlayback.player.currentTime }
    guard preparation?.stream.drawsPluginSubtitles == true else { return nil }
    return player.currentTime().seconds
  }
}
