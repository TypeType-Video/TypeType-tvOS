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

// A video sent to the queue of a TV, with what the TV shows before opening it.
struct LiveRemoteQueuedVideo: Codable, Equatable {
  let url: String
  let title: String
  let channel: String
  let thumbnail: String
  let durationSeconds: Int64

  init?(_ video: LiveVideoItem) {
    guard Self.isWebLink(video.url) else { return nil }
    url = video.url
    title = video.title
    channel = video.uploaderName
    thumbnail = Self.isWebLink(video.thumbnailURL) ? video.thumbnailURL : ""
    durationSeconds = max(video.duration, 0)
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    url = try values.decode(String.self, forKey: .url)
    guard Self.isWebLink(url) else {
      throw DecodingError.dataCorruptedError(forKey: .url, in: values, debugDescription: "Not a web link")
    }
    title = try values.decodeIfPresent(String.self, forKey: .title) ?? ""
    channel = try values.decodeIfPresent(String.self, forKey: .channel) ?? ""
    thumbnail = try values.decodeIfPresent(String.self, forKey: .thumbnail) ?? ""
    durationSeconds = max(try values.decodeIfPresent(Int64.self, forKey: .durationSeconds) ?? 0, 0)
  }

  var item: LiveVideoItem {
    LiveVideoItem(
      id: url, title: title, url: url, thumbnailURL: thumbnail, uploaderName: channel, uploaderURL: "",
      uploaderAvatarURL: "", duration: durationSeconds, viewCount: -1, uploadDate: "", uploaded: 0,
      streamType: "VIDEO_STREAM", isShortFormContent: false, uploaderVerified: false,
      isLive: false, isPostLive: false, isLiveContent: false, requiresMembership: false
    )
  }

  private static func isWebLink(_ value: String) -> Bool {
    ["http", "https"].contains(URL(string: value)?.scheme?.lowercased())
  }
}

enum LiveRemoteCommand: Equatable {
  case play
  case pause
  case wake
  case seek(positionMs: Int64)
  case skip(milliseconds: Int64)
  case open(url: String, positionMs: Int64? = nil)
  case queue(LiveRemoteQueuedVideo, next: Bool)
  case key(LiveRemoteKey)
  case text(String)
  case rename(String)
}

extension LiveRemoteCommand: Codable {
  private enum CodingKeys: String, CodingKey {
    case kind, positionMs, skipMs, url, video, key, text, name
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    switch try values.decode(String.self, forKey: .kind) {
    case "play": self = .play
    case "pause": self = .pause
    case "wake": self = .wake
    case "seek": self = .seek(positionMs: try values.decode(Int64.self, forKey: .positionMs))
    case "skip": self = .skip(milliseconds: try values.decode(Int64.self, forKey: .skipMs))
    case "open":
      self = .open(url: try values.decode(String.self, forKey: .url), positionMs: try values.decodeIfPresent(Int64.self, forKey: .positionMs))
    case "queue": self = .queue(try values.decode(LiveRemoteQueuedVideo.self, forKey: .video), next: false)
    case "queue_next": self = .queue(try values.decode(LiveRemoteQueuedVideo.self, forKey: .video), next: true)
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
    case let .open(url, position):
      try values.encode("open", forKey: .kind)
      try values.encode(url, forKey: .url)
      try values.encodeIfPresent(position, forKey: .positionMs)
    case let .queue(video, next):
      try values.encode(next ? "queue_next" : "queue", forKey: .kind)
      try values.encode(video, forKey: .video)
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
