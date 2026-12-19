import Foundation

// Which playlists hold a video. The playlist list only carries the first video of each, so membership comes from
// the playlists themselves, asked for when the picker opens.
@MainActor
final class LivePlaylistPickerModel: ObservableObject {
  enum State: Equatable {
    case loading
    case loaded
    case failed(String)
  }

  @Published private(set) var state = State.loading
  @Published private(set) var playlists: [LivePlaylist] = []
  @Published private(set) var changing: Set<String> = []
  @Published private(set) var isCreating = false
  @Published var errorMessage: String?

  let video: LiveVideoItem
  private let service: LivePlaylistsServiceProtocol
  private var known: Set<String> = []

  init(video: LiveVideoItem, service: LivePlaylistsServiceProtocol) {
    self.video = video
    self.service = service
  }

  func load() async {
    state = .loading
    do {
      playlists = try await service.playlists()
      state = .loaded
      for playlist in playlists where playlist.videoCount == 0 { known.insert(playlist.id) }
      for playlist in playlists where !known.contains(playlist.id) {
        let detail = try await service.playlist(id: playlist.id)
        known.insert(playlist.id)
        replace(detail)
      }
    } catch is CancellationError {
      return
    } catch {
      if playlists.isEmpty { state = .failed(text(for: error)) } else { errorMessage = text(for: error) }
    }
  }

  // Nil until the playlist's videos are known: adding before could save the video twice.
  func holds(_ playlist: LivePlaylist) -> Bool? {
    guard known.contains(playlist.id) else { return nil }
    return playlist.videos.contains { $0.url == video.url }
  }

  func toggle(_ playlist: LivePlaylist) async {
    guard let held = holds(playlist), changing.insert(playlist.id).inserted else { return }
    defer { changing.remove(playlist.id) }
    do {
      if held {
        try await service.removeVideo(id: playlist.id, videoURL: video.url)
        replace(playlist.with(videos: playlist.videos.filter { $0.url != video.url }))
      } else {
        let added = try await service.addVideo(id: playlist.id, video: video)
        replace(playlist.with(videos: playlist.videos + [added]))
      }
    } catch {
      errorMessage = text(for: error)
    }
  }

  func create(name: String) async {
    let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty, !isCreating else { return }
    isCreating = true
    defer { isCreating = false }
    do {
      let playlist = try await service.create(name: name, description: "")
      known.insert(playlist.id)
      playlists.append(playlist)
      await toggle(playlist)
    } catch {
      errorMessage = text(for: error)
    }
  }

  private func replace(_ playlist: LivePlaylist) {
    guard let index = playlists.firstIndex(where: { $0.id == playlist.id }) else { return }
    playlists[index] = playlist
  }

  private func text(for error: Error) -> String {
    (error as? LocalizedError)?.errorDescription ?? String(localized: "The playlists could not be updated.")
  }
}

private extension LivePlaylist {
  func with(videos: [LivePlaylistVideo]) -> LivePlaylist {
    LivePlaylist(id: id, name: name, description: description, videos: videos, createdAt: createdAt)
  }
}
