import Foundation

extension LivePlayerController {
  func openingStream(from service: LivePlaybackServiceProtocol) async throws -> LivePlaybackStream {
    let generation = loadGeneration
    return try await LiveProviderBlock.waitOut(onWait: { [weak self] in self?.noteProviderBlock($0, generation: generation) }) {
      video.isLive
        ? try await service.stream(for: video.url)
        : try await service.playbackStream(for: video.url)
    }
  }

  func providerBlockHandler(generation: Int) -> @Sendable (LiveProviderBlock?) -> Void {
    { [weak self] block in
      Task { @MainActor [weak self] in self?.noteProviderBlock(block, generation: generation) }
    }
  }

  // The time budgets measure the connection: they stop while YouTube keeps everyone waiting.
  func noteProviderBlock(_ block: LiveProviderBlock?, generation: Int) {
    guard generation == loadGeneration, !isTornDown else { return }
    providerBlock = block.map { LiveProviderBlockNotice($0, after: providerBlock) }
    if block != nil {
      startupWatchdog?.cancel()
      highResolutionWatchdog?.cancel()
    } else if startupTrace.isRunning {
      armStartupWatchdog()
      if let preparation { armHighResolutionWatchdog(for: preparation) }
    }
  }
}
