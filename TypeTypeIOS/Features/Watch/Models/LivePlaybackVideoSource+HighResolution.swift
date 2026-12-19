import Foundation

extension LivePlaybackVideoSource {
  // The "2160" of "2160p60 HDR": a wide film or a vertical video does not have that many lines.
  var tier: Int {
    let named = Self.height(fromResolution: resolution)
    if named > 0 { return named }
    return width > 0 && height > 0 ? min(width, height) : effectiveHeight
  }

  var isVP9: Bool {
    let codec = codec?.lowercased() ?? ""
    return codec.hasPrefix("vp9") || codec.hasPrefix("vp09")
  }

  var isHDR: Bool {
    resolution.localizedCaseInsensitiveContains("HDR") || codec?.lowercased().hasPrefix("vp09.02") == true
  }

  // Only our own player opens it, through the VP9 decoder.
  var isHighResolution: Bool {
    isSABR && isVP9 && itag > 0 && Self.highResolutionTiers.contains(tier)
  }

  private static let highResolutionTiers = 1_081...2_160
}
