import AVFoundation

extension DecodedVideoFeed {
  static let framesAhead = 8
  private static let decodingLimit = 4

  private enum Step {
    case decode(CMSampleBuffer, index: Int)
    case wait(Duration)
    case rest
  }

  func run(_ epoch: Int) async {
    while !Task.isCancelled {
      let now = output.now()
      let isRunning = output.isRunning()
      switch state({ next(&$0, epoch: epoch, now: now, isRunning: isRunning) }) {
      case let .decode(frame, index):
        decode(frame, index: index, epoch: epoch)
      case let .wait(delay):
        guard (try? await Task.sleep(for: delay)) != nil else { return }
      case .rest:
        return
      }
    }
  }

  private func next(_ state: inout State, epoch: Int, now: CMTime, isRunning: Bool) -> Step {
    guard state.epoch == epoch, state.failure == nil else { return .rest }
    guard let frame = state.waiting.first else {
      state.pump = nil
      return .rest
    }
    let time = CMSampleBufferGetPresentationTimeStamp(frame)
    let duration = CMSampleBufferGetDuration(frame)
    let reach = CMTimeMultiply(duration, multiplier: Int32(Self.framesAhead))
    if time - reach > max(now, state.origin) {
      return .wait(isRunning ? .milliseconds(12) : .milliseconds(60))
    }
    guard state.decoding.count < Self.decodingLimit else { return .wait(.milliseconds(2)) }
    state.waiting.removeFirst()
    let index = state.nextSubmitted
    state.nextSubmitted += 1
    state.decoding[index] = DecodingFrame(time: time, duration: duration, shown: !Self.isHidden(frame))
    return .decode(frame, index: index)
  }

  private func decode(_ frame: CMSampleBuffer, index: Int, epoch: Int) {
    let (decoder, shown) = state { ($0.decoder, $0.decoding[index]?.shown ?? false) }
    guard let decoder = usable(decoder, for: frame) else {
      return finish(index, epoch: epoch, result: .failure(.sessionLost))
    }
    decoder.decode(frame, shown: shown) { [weak self] result in
      self?.finish(index, epoch: epoch, result: result)
    }
  }

  // The system takes the session away when the app leaves the screen. A new one can only start on a key frame, and is
  // refused until the app is back.
  private func usable(_ decoder: FrameDecoding?, for frame: CMSampleBuffer) -> FrameDecoding? {
    let (isLost, inBackground) = state { ($0.isSessionLost, $0.inBackground) }
    guard isLost else { return decoder }
    guard !inBackground, Self.isSync(frame) else { return nil }
    do {
      return try rebuildDecoder()
    } catch {
      fail(error as? VideoDecoderFailure ?? .sessionLost)
      return nil
    }
  }

  private func finish(_ index: Int, epoch: Int, result: Result<CVImageBuffer?, VideoDecoderFailure>) {
    let now = output.now()
    let isRunning = output.isRunning()
    let (waiters, failure) = state { state -> ([CheckedContinuation<Void, Never>], VideoDecoderFailure?) in
      guard state.epoch == epoch, state.failure == nil else { return ([], nil) }
      state.decoding[index]?.result = result
      var failure: VideoDecoderFailure?
      // Pictures come back in any order; the layer wants them in theirs.
      while let frame = state.decoding[state.nextShown], let result = frame.result {
        state.decoding[state.nextShown] = nil
        state.nextShown += 1
        failure = settle(frame, result, state: &state, now: now, isRunning: isRunning) ?? failure
      }
      guard state.hasShownFrame else { return ([], failure) }
      defer { state.firstFrameWaiters = [] }
      return (state.firstFrameWaiters, failure)
    }
    waiters.forEach { $0.resume() }
    if let failure { fail(failure) }
  }

  private func settle(
    _ frame: DecodingFrame,
    _ result: Result<CVImageBuffer?, VideoDecoderFailure>,
    state: inout State,
    now: CMTime,
    isRunning: Bool
  ) -> VideoDecoderFailure? {
    switch result {
    case .failure(.sessionLost):
      state.isSessionLost = true
      // Off screen there is no picture to wait for, and the sound must not.
      if state.inBackground { state.hasShownFrame = true }
      return nil
    case let .failure(failure):
      state.monitor.noteFailed()
      return state.monitor.isBroken ? failure : tooSlow(state.monitor)
    case let .success(image):
      guard frame.shown else { return nil }
      let isLate = state.hasShownFrame && isRunning && frame.time + frame.duration < now
      guard let image, !isLate, let picture = picture(image, frame: frame, state: &state) else {
        state.monitor.noteLate()
        return tooSlow(state.monitor)
      }
      state.monitor.noteShown()
      state.hasShownFrame = true
      // Under the lock: a restart that comes in now must find this picture already in the layer it is about to flush.
      output.show(picture)
      return nil
    }
  }

  private func tooSlow(_ monitor: FrameDropMonitor) -> VideoDecoderFailure? {
    monitor.isTooSlow ? .tooSlow(dropped: monitor.recentDrops, of: FrameDropMonitor.window) : nil
  }

  private func picture(_ image: CVImageBuffer, frame: DecodingFrame, state: inout State) -> CMSampleBuffer? {
    color?.mark(image)
    if state.pictureFormat.map({ !CMVideoFormatDescriptionMatchesImageBuffer($0, imageBuffer: image) }) ?? true {
      state.pictureFormat = nil
      CMVideoFormatDescriptionCreateForImageBuffer(
        allocator: kCFAllocatorDefault,
        imageBuffer: image,
        formatDescriptionOut: &state.pictureFormat
      )
    }
    guard let format = state.pictureFormat else { return nil }
    var timing = CMSampleTimingInfo(duration: frame.duration, presentationTimeStamp: frame.time, decodeTimeStamp: .invalid)
    var picture: CMSampleBuffer?
    CMSampleBufferCreateReadyWithImageBuffer(
      allocator: kCFAllocatorDefault,
      imageBuffer: image,
      formatDescription: format,
      sampleTiming: &timing,
      sampleBufferOut: &picture
    )
    return picture
  }

  private static func isHidden(_ frame: CMSampleBuffer) -> Bool {
    attachment(kCMSampleAttachmentKey_DoNotDisplay, of: frame)
  }

  private static func isSync(_ frame: CMSampleBuffer) -> Bool {
    !attachment(kCMSampleAttachmentKey_NotSync, of: frame)
  }

  private static func attachment(_ key: CFString, of frame: CMSampleBuffer) -> Bool {
    let attachments = CMSampleBufferGetSampleAttachmentsArray(frame, createIfNecessary: false) as? [[CFString: Any]]
    return attachments?.first?[key] as? Bool ?? false
  }
}
