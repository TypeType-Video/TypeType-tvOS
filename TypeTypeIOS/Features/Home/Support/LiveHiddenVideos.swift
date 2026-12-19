import SwiftUI

// The server leaves blocked videos and channels out of its next answers; lists already on screen drop them here.
@MainActor
final class LiveHiddenVideos: ObservableObject {
  @Published private(set) var videoURLs: Set<String> = []
  @Published private(set) var channelURLs: Set<String> = []
  @Published var hidesMembersOnly = false
  @Published private var placeIDs: [LiveHiddenPlace: Set<String>] = [:]
  private var confirmedPlaceIDs: [LiveHiddenPlace: Set<String>] = [:]

  func hides(_ video: LiveVideoItem) -> Bool {
    videoURLs.contains(video.url)
      || (!video.uploaderURL.isEmpty && channelURLs.contains(video.uploaderURL))
      || (hidesMembersOnly && video.requiresMembership)
  }

  func visible(_ videos: [LiveVideoItem]) -> [LiveVideoItem] {
    guard !videoURLs.isEmpty || !channelURLs.isEmpty || hidesMembersOnly else { return videos }
    return videos.filter { !hides($0) }
  }

  func hide(_ kind: LiveContentControlKind, url: String) {
    switch kind {
    case .blockedVideos: videoURLs.insert(url)
    case .blockedChannels: channelURLs.insert(url)
    case .blockedKeywords, .allowedChannels: return
    }
  }

  func show(_ kind: LiveContentControlKind, url: String) {
    switch kind {
    case .blockedVideos: videoURLs.remove(url)
    case .blockedChannels: channelURLs.remove(url)
    case .blockedKeywords, .allowedChannels: return
    }
  }

  func visible(_ videos: [LiveVideoItem], in place: LiveHiddenPlace) -> [LiveVideoItem] {
    visible(videos).filter { !isHidden($0, in: place) }
  }

  func isHidden(_ video: LiveVideoItem, in place: LiveHiddenPlace) -> Bool {
    hiddenIDs(in: place).contains(video.canonicalID)
  }

  func hiddenIDs(in place: LiveHiddenPlace) -> Set<String> {
    placeIDs[place] ?? []
  }

  func setHidden(_ isHidden: Bool, _ video: LiveVideoItem, in place: LiveHiddenPlace) {
    confirmedPlaceIDs[place]?.remove(video.canonicalID)
    if isHidden {
      placeIDs[place, default: []].insert(video.canonicalID)
    } else {
      placeIDs[place]?.remove(video.canonicalID)
    }
  }

  func confirm(_ video: LiveVideoItem, in place: LiveHiddenPlace) {
    confirmedPlaceIDs[place, default: []].insert(video.canonicalID)
  }

  // Taken before a list reloads: only what the server had already saved by then can be left to its answer.
  func confirmedIDs(in place: LiveHiddenPlace) -> Set<String> {
    confirmedPlaceIDs[place] ?? []
  }

  func forget(_ ids: Set<String>, in place: LiveHiddenPlace) {
    guard !ids.isEmpty else { return }
    placeIDs[place]?.subtract(ids)
    confirmedPlaceIDs[place]?.subtract(ids)
  }

  func clear() {
    videoURLs = []
    channelURLs = []
    placeIDs = [:]
    confirmedPlaceIDs = [:]
  }
}

struct LiveHiddenVideosReader<Content: View>: View {
  @ObservedObject var hidden: LiveHiddenVideos
  @ViewBuilder let content: (LiveHiddenVideos) -> Content

  init(_ hidden: LiveHiddenVideos, @ViewBuilder content: @escaping (LiveHiddenVideos) -> Content) {
    self.hidden = hidden
    self.content = content
  }

  var body: some View {
    content(hidden)
  }
}
