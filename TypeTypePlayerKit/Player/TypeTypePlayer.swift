import AVFoundation

@MainActor
public final class TypeTypePlayer {
  public private(set) var state: TypeTypePlayerState = .idle
  public private(set) var failure: Error?
  private var wantsPlay = false
  public var onStateChange: ((TypeTypePlayerState) -> Void)?
  public var onStart: (() -> Void)?
  public var onTime: ((TimeInterval) -> Void)?

  private let renderer: SampleBufferRenderer
  private let engine: PlaybackEngine
  private var timeObserver: Any?
  private var prepareTask: Task<Void, Never>?

  public init(source: MediaSegmentSource, configuration: TypeTypePlayerConfiguration = TypeTypePlayerConfiguration()) {
    let renderer = SampleBufferRenderer()
    self.renderer = renderer
    var forward: ((PlaybackEngineEvent) -> Void)?
    engine = PlaybackEngine(source: source, renderer: renderer, configuration: configuration) { event in
      Task { @MainActor in forward?(event) }
    }
    forward = { [weak self] event in self?.apply(event) }
    timeObserver = renderer.synchronizer.addPeriodicTimeObserver(
      forInterval: CMTime(value: 1, timescale: 2),
      queue: .main
    ) { [weak self] time in
      MainActor.assumeIsolated { self?.onTime?(time.seconds) }
    }
  }

  public var videoLayer: AVSampleBufferDisplayLayer { renderer.displayLayer }

  public func bufferedAhead() async -> TimeInterval {
    guard let end = await engine.bufferedUntil() else { return 0 }
    return max(end - currentTime, 0)
  }
  // True while it waits for data as well.
  public var isMeantToPlay: Bool { wantsPlay && state != .ended }
  public var currentTime: TimeInterval { max(renderer.currentTime.seconds, 0) }
  public var isMuted: Bool {
    get { renderer.audioRenderer.isMuted }
    set { renderer.audioRenderer.isMuted = newValue }
  }
  public var volume: Float {
    get { renderer.audioRenderer.volume }
    set { renderer.audioRenderer.volume = newValue }
  }

  public func start(at time: TimeInterval, autoplay: Bool) {
    wantsPlay = autoplay
    prepareTask?.cancel()
    prepareTask = Task { [engine] in
      do {
        try await engine.prepare(at: time, autoplay: autoplay)
      } catch is CancellationError {
        return
      } catch {
        await MainActor.run { self.apply(.failed(error)) }
      }
    }
  }

  public func play() {
    wantsPlay = true
    Task { [engine] in await engine.play() }
  }

  public func pause() {
    wantsPlay = false
    Task { [engine] in await engine.pause() }
  }

  public func seek(to time: TimeInterval) {
    Task { [engine] in await engine.seek(to: time) }
  }

  public func setRate(_ rate: Float) {
    Task { [engine] in await engine.setRate(rate) }
  }

  public func setVideoEnabled(_ enabled: Bool) {
    Task { [engine] in await engine.setTrack(.video, enabled: enabled) }
  }

  public func enteredBackground() {
    Task { [engine] in await engine.setInBackground(true) }
  }

  public func enteredForeground() {
    Task { [engine] in
      await engine.setInBackground(false)
      await engine.recoverDecoderIfNeeded()
    }
  }

  // Runs once, when the format and the frame rate are known and before the first picture.
  public func prepareDisplay(_ gate: @escaping @Sendable (CMFormatDescription, Double) async -> Void) async {
    await engine.setPresentationGate(gate)
  }

  public func videoReport() async -> VideoPlaybackReport? {
    await engine.videoReport()
  }

  public func stop() {
    prepareTask?.cancel()
    if let timeObserver {
      renderer.synchronizer.removeTimeObserver(timeObserver)
      self.timeObserver = nil
    }
    Task { [engine] in await engine.stop() }
  }

  private func apply(_ event: PlaybackEngineEvent) {
    switch event {
    case .started:
      onStart?()
    case let .state(newState):
      change(to: newState)
    case let .failed(error):
      failure = error
      change(to: .failed(String(describing: error)))
    }
  }

  private func change(to newState: TypeTypePlayerState) {
    guard newState != state else { return }
    state = newState
    onStateChange?(newState)
  }
}
