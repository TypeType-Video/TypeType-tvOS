import AVFoundation
@testable import TypeTypePlayerKit

final class Counter: @unchecked Sendable {
  private let lock = NSLock()
  private var count = 0
  var value: Int { lock.withLock { count } }
  func add() { lock.withLock { count += 1 } }
}

final class FakeScreen: @unchecked Sendable {
  private let lock = NSLock()
  private var time = CMTime.zero
  private var running = false
  private var shown: [CMSampleBuffer] = []

  var frames: [Double] { lock.withLock { shown.map { CMSampleBufferGetPresentationTimeStamp($0).seconds } } }
  var image: CVImageBuffer? { lock.withLock { shown.last.flatMap(CMSampleBufferGetImageBuffer) } }

  func move(to seconds: Double, running: Bool) {
    lock.withLock {
      time = CMTime(seconds: seconds, preferredTimescale: 600)
      self.running = running
    }
  }

  var output: DecodedVideoFeed.Output {
    DecodedVideoFeed.Output(
      now: { self.lock.withLock { self.time } },
      isRunning: { self.lock.withLock { self.running } },
      show: { frame in self.lock.withLock { self.shown.append(frame) } }
    )
  }
}

final class FakeDecoders: @unchecked Sendable {
  private let lock = NSLock()
  private var answers: [() -> Void] = []
  private(set) var made = 0
  private(set) var decoded = 0
  var refuses = false
  var breaks = false
  var losesSession = false
  var holds = false
  var delays = false

  var held: Int { lock.withLock { answers.count } }

  func make() throws -> FrameDecoding {
    if refuses { throw VideoDecoderFailure.refused(-12_906) }
    lock.withLock { made += 1 }
    return Decoder(owner: self)
  }

  func releaseHeld() {
    lock.withLock {
      defer { answers = [] }
      return answers
    }.forEach { $0() }
  }

  private final class Decoder: FrameDecoding, @unchecked Sendable {
    let owner: FakeDecoders
    init(owner: FakeDecoders) { self.owner = owner }

    func decode(
      _ frame: CMSampleBuffer,
      shown: Bool,
      completion: @escaping @Sendable (Result<CVImageBuffer?, VideoDecoderFailure>) -> Void
    ) {
      let index = owner.lock.withLock { () -> Int in
        owner.decoded += 1
        return owner.decoded
      }
      if owner.losesSession { return completion(.failure(.sessionLost)) }
      if owner.breaks { return completion(.failure(.broken(-12_909))) }
      var image: CVPixelBuffer?
      if shown { CVPixelBufferCreate(nil, 16, 16, kCVPixelFormatType_32BGRA, nil, &image) }
      nonisolated(unsafe) let picture = image
      let answer: @Sendable () -> Void = { completion(.success(picture)) }
      if owner.holds {
        owner.lock.withLock { owner.answers.append(answer) }
      } else if owner.delays {
        DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(index % 3 * 4), execute: answer)
      } else {
        answer()
      }
    }

    func invalidate() {}
  }
}
