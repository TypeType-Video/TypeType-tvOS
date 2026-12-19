import Foundation

@MainActor
final class LiveVideoLibraryActionsViewModel: ObservableObject {
  @Published private(set) var isLoading = true
  @Published private(set) var isBusy = false
  @Published private(set) var reaction: LiveVideoReaction?
  @Published private(set) var offersDislike = false
  @Published private(set) var isInWatchLater = false
  @Published private(set) var message: String?
  @Published private(set) var errorMessage: String?

  let video: LiveVideoItem
  private let library: LiveLibraryServiceProtocol
  private let reactions: LiveVideoReactions

  init(
    video: LiveVideoItem,
    library: LiveLibraryServiceProtocol,
    reactions: LiveVideoReactions
  ) {
    self.video = video
    self.library = library
    self.reactions = reactions
    reactions.$reactions.map { $0[video.url] }.removeDuplicates().assign(to: &$reaction)
    reactions.$offersDislike.removeDuplicates().assign(to: &$offersDislike)
  }

  func prepare() async {
    guard isLoading else { return }
    do {
      async let reactionRequest: Void = reactions.load(video.url)
      async let watchLaterRequest = library.watchLater()
      let (_, watchLater) = try await (reactionRequest, watchLaterRequest)
      isInWatchLater = watchLater.contains { $0.url == video.url }
    } catch is CancellationError {
      return
    } catch {
      errorMessage = text(for: error)
    }
    isLoading = false
  }

  func toggle(_ reaction: LiveVideoReaction) async {
    do {
      try await reactions.toggle(reaction, for: video.url)
    } catch {
      errorMessage = text(for: error)
    }
  }

  func toggleWatchLater() async {
    await perform {
      if isInWatchLater {
        try await library.removeWatchLater(videoURL: video.url)
        isInWatchLater = false
        message = "Removed from Watch later"
      } else {
        _ = try await library.addWatchLater(video: video)
        isInWatchLater = true
        message = "Saved to Watch later"
      }
    }
  }

  func dismissError() {
    errorMessage = nil
  }

  private func perform(
    _ operation: () async throws -> Void
  ) async {
    guard !isBusy else { return }
    isBusy = true
    defer { isBusy = false }
    do {
      try await operation()
    } catch {
      errorMessage = text(for: error)
    }
  }

  private func text(for error: Error) -> String {
    (error as? LocalizedError)?.errorDescription
      ?? "The library could not be updated."
  }
}
