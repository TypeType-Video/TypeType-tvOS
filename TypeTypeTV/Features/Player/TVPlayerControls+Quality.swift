import Foundation

extension LivePlayerController {
  var currentHeight: Int? {
    guard !audioOnly else { return nil }
    if let playing = preparation?.video { return playing.tier }
    let size = player.currentItem?.presentationSize ?? .zero
    let side = Int(min(size.width, size.height))
    return side > 0 ? side : selectedVideoResolution
  }

  var qualitySymbol: String {
    (currentHeight ?? 0) >= 2_160 ? "4k.tv" : "tv"
  }

  var qualityLabel: String {
    guard !isAutomaticQuality, let height = currentHeight else { return String(localized: "Auto") }
    return "\(height)p"
  }
}
