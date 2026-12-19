import AVFoundation

extension PlaybackEngine {
  var feed: DecodedVideoFeed? { tracks[.video]?.feed }

  func prepareFeed() throws {
    guard let track = tracks[.video], track.feed == nil, VideoDecoderSupport.needsDecoder(track.format) else { return }
    let renderer = renderer
    let format = track.format
    let output = DecodedVideoFeed.Output(
      now: { renderer.currentTime },
      isRunning: { renderer.rate > 0 },
      show: { renderer.enqueue($0, for: .video) }
    )
    let makeDecoder = makeDecoder
    let feed = try DecodedVideoFeed(color: track.info.color, output: output) { try makeDecoder(format) }
    feed.onFailure = { [weak self] failure in
      Task { [weak self] in await self?.decoderFailed(failure) }
    }
    tracks[.video]?.feed = feed
    let codec = track.info.codec.description
    let isHDR = track.info.color?.isHDR == true
    Self.log.notice("decoder open codec=\(codec, privacy: .public) \(track.info.width)x\(track.info.height) bits=\(track.info.color?.bitDepth ?? 8) hdr=\(isHDR)")
  }

  // The clock starts on a picture, never on a promise of one: from a key frame the decoder may have seconds of hidden
  // frames to go through first.
  func showFirstFrame(of segment: CMSampleBuffer, feed: DecodedVideoFeed, generation current: Int) async throws {
    if !hasPassedGate, let presentationGate, let format = tracks[.video]?.format {
      hasPassedGate = true
      let duration = CMSampleBufferGetOutputDuration(segment).seconds
      let frames = Double(CMSampleBufferGetNumSamples(segment))
      await presentationGate(format, duration > 0 ? frames / duration : 0)
      try checkCurrent(current)
    }
    try await feed.waitForFirstFrame()
    try checkCurrent(current)
  }

  func setPresentationGate(_ gate: (@Sendable (CMFormatDescription, Double) async -> Void)?) {
    presentationGate = gate
  }

  func setInBackground(_ inBackground: Bool) {
    feed?.setInBackground(inBackground)
  }

  func videoReport() -> VideoPlaybackReport? {
    guard let track = tracks[.video] else { return nil }
    let monitor = feed?.state { $0.monitor }
    return VideoPlaybackReport(
      codec: track.info.codec.description,
      width: track.info.width,
      height: track.info.height,
      isHDR: track.info.color?.isHDR == true,
      usesDecoder: track.feed != nil,
      shownFrames: monitor?.shown ?? 0,
      droppedFrames: monitor?.dropped ?? 0,
      failedFrames: monitor?.failed ?? 0
    )
  }

  private func decoderFailed(_ failure: VideoDecoderFailure) {
    fail(failure, generation: generation)
  }
}

public struct VideoPlaybackReport: Equatable, Sendable {
  public let codec: String
  public let width: Int
  public let height: Int
  public let isHDR: Bool
  public let usesDecoder: Bool
  public let shownFrames: Int
  public let droppedFrames: Int
  public let failedFrames: Int
}
