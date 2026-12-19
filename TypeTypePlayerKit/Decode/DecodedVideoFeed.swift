import AVFoundation

// Turns compressed segments into pictures a few frames ahead of the clock: a decoded 4K picture weighs about 25 MB, so
// only a handful may wait at a time.
final class DecodedVideoFeed: @unchecked Sendable {
  struct Output {
    let now: @Sendable () -> CMTime
    let isRunning: @Sendable () -> Bool
    let show: @Sendable (CMSampleBuffer) -> Void
  }

  struct State {
    var epoch = 0
    var origin = CMTime.zero
    var waiting: [CMSampleBuffer] = []
    var decoding: [Int: DecodingFrame] = [:]
    var nextSubmitted = 0
    var nextShown = 0
    var monitor = FrameDropMonitor()
    var hasShownFrame = false
    var failure: VideoDecoderFailure?
    var isSessionLost = false
    var inBackground = false
    var firstFrameWaiters: [CheckedContinuation<Void, Never>] = []
    var pump: Task<Void, Never>?
    var decoder: FrameDecoding?
    var pictureFormat: CMVideoFormatDescription?
  }

  struct DecodingFrame {
    let time: CMTime
    let duration: CMTime
    let shown: Bool
    var result: Result<CVImageBuffer?, VideoDecoderFailure>?
  }

  let output: Output
  let color: VideoColor?
  private let makeDecoder: @Sendable () throws -> FrameDecoding
  private let lock = NSLock()
  private var guarded = State()
  var onFailure: (@Sendable (VideoDecoderFailure) -> Void)?

  init(
    color: VideoColor?,
    output: Output,
    makeDecoder: @escaping @Sendable () throws -> FrameDecoding
  ) throws {
    self.color = color
    self.output = output
    self.makeDecoder = makeDecoder
    guarded.decoder = try makeDecoder()
  }

  func state<Value>(_ body: (inout State) -> Value) -> Value {
    lock.withLock { body(&guarded) }
  }

  // Everything decoded for an earlier position is forgotten, frames still inside the decoder included.
  func restart(at time: CMTime) {
    let waiters = state { state -> [CheckedContinuation<Void, Never>] in
      state.epoch += 1
      state.origin = time
      state.waiting = []
      state.decoding = [:]
      state.nextSubmitted = 0
      state.nextShown = 0
      state.hasShownFrame = false
      state.monitor.startOver()
      state.pump?.cancel()
      state.pump = nil
      defer { state.firstFrameWaiters = [] }
      return state.firstFrameWaiters
    }
    waiters.forEach { $0.resume() }
  }

  func enqueue(_ segment: CMSampleBuffer) throws {
    let frames = try (0..<CMSampleBufferGetNumSamples(segment)).map { try Self.frame(at: $0, of: segment) }
    state { state in
      state.waiting += frames
      guard state.pump == nil else { return }
      let epoch = state.epoch
      state.pump = Task.detached(priority: .userInitiated) { [weak self] in await self?.run(epoch) }
    }
  }

  func waitForFirstFrame() async throws {
    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
      let isOver = state { state -> Bool in
        if state.hasShownFrame || state.failure != nil { return true }
        state.firstFrameWaiters.append(continuation)
        return false
      }
      if isOver { continuation.resume() }
    }
    if let failure = state({ $0.failure }) { throw failure }
  }

  func setInBackground(_ inBackground: Bool) {
    state { $0.inBackground = inBackground }
  }

  var isSessionLost: Bool { state { $0.isSessionLost } }
  var failure: VideoDecoderFailure? { state { $0.failure } }

  func stop() {
    restart(at: .zero)
    state { state -> FrameDecoding? in
      defer { state.decoder = nil }
      return state.decoder
    }?.invalidate()
  }

  func fail(_ failure: VideoDecoderFailure) {
    let waiters = state { state -> [CheckedContinuation<Void, Never>]? in
      guard state.failure == nil else { return nil }
      state.failure = failure
      state.waiting = []
      state.pump?.cancel()
      defer { state.firstFrameWaiters = [] }
      return state.firstFrameWaiters
    }
    guard let waiters else { return }
    waiters.forEach { $0.resume() }
    onFailure?(failure)
  }

  func rebuildDecoder() throws -> FrameDecoding {
    let decoder = try makeDecoder()
    state { state in
      state.decoder = decoder
      state.isSessionLost = false
    }
    return decoder
  }

  private static func frame(at index: Int, of segment: CMSampleBuffer) throws -> CMSampleBuffer {
    var frame: CMSampleBuffer?
    let status = CMSampleBufferCopySampleBufferForRange(
      allocator: kCFAllocatorDefault,
      sampleBuffer: segment,
      sampleRange: CFRange(location: index, length: 1),
      sampleBufferOut: &frame
    )
    guard status == noErr, let frame else { throw MP4MediaError.sampleBuffer(status) }
    return frame
  }
}
