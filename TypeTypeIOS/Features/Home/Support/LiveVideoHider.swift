import Foundation

@MainActor
final class LiveVideoHider {
  private let service: LiveHiddenPlaceServiceProtocol?
  private let hidden: LiveHiddenVideos

  init(service: LiveHiddenPlaceServiceProtocol?, hidden: LiveHiddenVideos) {
    self.service = service
    self.hidden = hidden
  }

  var isAvailable: Bool { service != nil }

  func setHidden(_ isHidden: Bool, _ video: LiveVideoItem, in place: LiveHiddenPlace) async throws {
    guard let service else { throw LiveHiddenPlaceError.unsupportedInstance }
    let before = hidden.isHidden(video, in: place)
    hidden.setHidden(isHidden, video, in: place)
    do {
      try await service.setHidden(isHidden, videoURL: video.url, in: place)
      hidden.confirm(video, in: place)
    } catch {
      hidden.setHidden(before, video, in: place)
      throw error
    }
  }
}
