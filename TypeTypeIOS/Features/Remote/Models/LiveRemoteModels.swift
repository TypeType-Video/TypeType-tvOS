import Foundation

enum LiveRemoteKey: String, Codable, CaseIterable {
  case up, down, left, right, ok, back, home
  case volumeUp = "volume_up"
  case volumeDown = "volume_down"
  case mute
}

enum LiveRemoteScreen: String, Codable {
  case home, browse, search, detail, player, settings, screensaver
}

struct LiveRemoteVideo: Codable, Equatable {
  let url: String
  let title: String
  let channel: String
  let thumbnail: String
}

// What a TV shows, as it publishes it and as a phone reads it back.
struct LiveRemoteState: Codable, Equatable, Identifiable {
  var deviceID: String
  var name: String
  var screen: LiveRemoteScreen
  var video: LiveRemoteVideo?
  var positionMs: Int64
  var durationMs: Int64
  var playing: Bool
  var updatedAt: Int64

  var id: String { deviceID }

  init(
    deviceID: String, name: String, screen: LiveRemoteScreen, video: LiveRemoteVideo? = nil,
    positionMs: Int64 = 0, durationMs: Int64 = 0, playing: Bool = false, updatedAt: Int64 = 0
  ) {
    self.deviceID = deviceID
    self.name = name
    self.screen = screen
    self.video = video
    self.positionMs = positionMs
    self.durationMs = durationMs
    self.playing = playing
    self.updatedAt = updatedAt
  }

  private enum CodingKeys: String, CodingKey {
    case deviceID = "deviceId"
    case name, screen, video, positionMs, durationMs, playing, updatedAt
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    deviceID = try values.decode(String.self, forKey: .deviceID)
    name = try values.decodeIfPresent(String.self, forKey: .name) ?? ""
    screen = (try? values.decodeIfPresent(LiveRemoteScreen.self, forKey: .screen)) ?? .home
    video = try? values.decodeIfPresent(LiveRemoteVideo.self, forKey: .video)
    positionMs = try values.decodeIfPresent(Int64.self, forKey: .positionMs) ?? 0
    durationMs = try values.decodeIfPresent(Int64.self, forKey: .durationMs) ?? 0
    playing = try values.decodeIfPresent(Bool.self, forKey: .playing) ?? false
    updatedAt = try values.decodeIfPresent(Int64.self, forKey: .updatedAt) ?? 0
  }
}

enum LiveRemoteCommand: Equatable {
  case play
  case pause
  case wake
  case seek(positionMs: Int64)
  case skip(milliseconds: Int64)
  case open(url: String)
  case key(LiveRemoteKey)
  case text(String)
  case rename(String)
}

extension LiveRemoteCommand: Codable {
  private enum CodingKeys: String, CodingKey {
    case kind, positionMs, skipMs, url, key, text, name
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    switch try values.decode(String.self, forKey: .kind) {
    case "play": self = .play
    case "pause": self = .pause
    case "wake": self = .wake
    case "seek": self = .seek(positionMs: try values.decode(Int64.self, forKey: .positionMs))
    case "skip": self = .skip(milliseconds: try values.decode(Int64.self, forKey: .skipMs))
    case "open": self = .open(url: try values.decode(String.self, forKey: .url))
    case "key": self = .key(try values.decode(LiveRemoteKey.self, forKey: .key))
    case "text": self = .text(try values.decodeIfPresent(String.self, forKey: .text) ?? "")
    case "rename": self = .rename(try values.decode(String.self, forKey: .name))
    default: throw DecodingError.dataCorruptedError(forKey: .kind, in: values, debugDescription: "Unknown remote command")
    }
  }

  func encode(to encoder: Encoder) throws {
    var values = encoder.container(keyedBy: CodingKeys.self)
    switch self {
    case .play: try values.encode("play", forKey: .kind)
    case .pause: try values.encode("pause", forKey: .kind)
    case .wake: try values.encode("wake", forKey: .kind)
    case let .seek(position):
      try values.encode("seek", forKey: .kind)
      try values.encode(position, forKey: .positionMs)
    case let .skip(milliseconds):
      try values.encode("skip", forKey: .kind)
      try values.encode(milliseconds, forKey: .skipMs)
    case let .open(url):
      try values.encode("open", forKey: .kind)
      try values.encode(url, forKey: .url)
    case let .key(key):
      try values.encode("key", forKey: .kind)
      try values.encode(key, forKey: .key)
    case let .text(text):
      try values.encode("text", forKey: .kind)
      try values.encode(text, forKey: .text)
    case let .rename(name):
      try values.encode("rename", forKey: .kind)
      try values.encode(name, forKey: .name)
    }
  }
}

// The server refuses a command a TV cannot take: offline, too many in a second, or not understood.
enum LiveRemoteFailure: Error, Equatable {
  case unsupported
  case offline
  case tooFast
  case refused
}
