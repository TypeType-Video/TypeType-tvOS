import SwiftUI

struct LiveAppPreferences: Codable, Equatable {
  var accentColor = LiveAccentColor.red
  var customAccentHex: String? = nil
  var appearanceMode = LiveAppearanceMode.system
  var appearanceAmoled = false
  var appearanceTheme = LiveAppearanceTheme.typetype
  var appearanceFont = LiveAppearanceFont.system
  var appearanceMotion = LiveAppearanceMotion.subtle
  var playerDoubleTapSeekEnabled = true
  var playerDoubleTapSeekSeconds = 10
  var playerPreferredCodec = "recommended"
  var playerMobileDataQuality = "1080p"
  var playerSwipeSeekEnabled = true
  var playerSwipeBrightnessVolumeEnabled = true
  var playerLongPressSpeedEnabled = true
  var playerAccessibleControlsEnabled = false
  var playerAutoplayCountdownSeconds = 10
  var playerAudioOnlyPlayback = false
  var playerPauseInBackground = false
  var danmakuEnabled = false
  var danmakuSpeed = 1.0
  var danmakuSize = 1.0
  var commentsAnimateGIFs = false

  var accent: Color {
    guard accentColor == .custom else { return accentColor.color }
    return customAccentHex.flatMap(Color.init(hex:)) ?? .accentColor
  }

  enum CodingKeys: String, CodingKey {
    case accentColor, customAccentHex, appearanceMode, appearanceAmoled
    case appearanceTheme, appearanceFont, appearanceMotion
    case playerDoubleTapSeekEnabled = "playerDoubleTapSeek"
    case playerDoubleTapSeekSeconds = "playerDoubleTapSeekSeconds"
    case playerPreferredCodec, playerMobileDataQuality, playerSwipeSeekEnabled
    case playerSwipeBrightnessVolumeEnabled
    case playerLongPressSpeedEnabled, playerAccessibleControlsEnabled
    case playerAutoplayCountdownSeconds
    case playerAudioOnlyPlayback, playerPauseInBackground
    case danmakuEnabled, danmakuSpeed, danmakuSize
    case commentsAnimateGIFs
  }

  init() {}

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    customAccentHex = try values.decodeIfPresent(
      String.self, forKey: .customAccentHex
    )
    accentColor = try values.decodeIfPresent(
      LiveAccentColor.self, forKey: .accentColor
    ) ?? .red
    appearanceMode = try values.decodeIfPresent(
      LiveAppearanceMode.self, forKey: .appearanceMode
    ) ?? .system
    appearanceAmoled = try values.decodeIfPresent(
      Bool.self, forKey: .appearanceAmoled
    ) ?? false
    appearanceTheme = try values.decodeIfPresent(
      LiveAppearanceTheme.self, forKey: .appearanceTheme
    ) ?? .typetype
    appearanceFont = try values.decodeIfPresent(
      LiveAppearanceFont.self, forKey: .appearanceFont
    ) ?? .system
    appearanceMotion = try values.decodeIfPresent(
      LiveAppearanceMotion.self, forKey: .appearanceMotion
    ) ?? .subtle
    playerDoubleTapSeekEnabled = try values.decodeIfPresent(
      Bool.self, forKey: .playerDoubleTapSeekEnabled
    ) ?? true
    playerDoubleTapSeekSeconds = try values.decodeIfPresent(
      Int.self, forKey: .playerDoubleTapSeekSeconds
    ) ?? 10
    playerPreferredCodec = try values.decodeIfPresent(
      String.self, forKey: .playerPreferredCodec
    ) ?? "recommended"
    playerMobileDataQuality = try values.decodeIfPresent(
      String.self, forKey: .playerMobileDataQuality
    ) ?? "1080p"
    playerSwipeSeekEnabled = try values.decodeIfPresent(
      Bool.self, forKey: .playerSwipeSeekEnabled
    ) ?? true
    playerSwipeBrightnessVolumeEnabled = try values.decodeIfPresent(
      Bool.self, forKey: .playerSwipeBrightnessVolumeEnabled
    ) ?? true
    playerLongPressSpeedEnabled = try values.decodeIfPresent(
      Bool.self, forKey: .playerLongPressSpeedEnabled
    ) ?? true
    playerAccessibleControlsEnabled = try values.decodeIfPresent(
      Bool.self, forKey: .playerAccessibleControlsEnabled
    ) ?? false
    playerAutoplayCountdownSeconds = try values.decodeIfPresent(
      Int.self, forKey: .playerAutoplayCountdownSeconds
    ) ?? 10
    playerAudioOnlyPlayback = try values.decodeIfPresent(
      Bool.self, forKey: .playerAudioOnlyPlayback
    ) ?? false
    playerPauseInBackground = try values.decodeIfPresent(
      Bool.self, forKey: .playerPauseInBackground
    ) ?? false
    danmakuEnabled = try values.decodeIfPresent(
      Bool.self, forKey: .danmakuEnabled
    ) ?? false
    danmakuSpeed = try values.decodeIfPresent(
      Double.self, forKey: .danmakuSpeed
    ) ?? 1
    danmakuSize = try values.decodeIfPresent(
      Double.self, forKey: .danmakuSize
    ) ?? 1
    commentsAnimateGIFs = try values.decodeIfPresent(
      Bool.self, forKey: .commentsAnimateGIFs
    ) ?? false
  }
}
