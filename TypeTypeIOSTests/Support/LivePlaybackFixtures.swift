import Foundation
@testable import TypeTypeIOS

enum LivePlaybackFixtures {
  // The qualities YouTube gives a 4K HDR video, as the instance names them.
  static let youtube4K = [
    video(itag: 298, "720p60", codec: "avc1.64002a", bitrate: 3_500_000, size: (1_280, 720)),
    video(itag: 299, "1080p60", codec: "avc1.64002a", bitrate: 5_800_000, size: (1_920, 1_080)),
    video(itag: 303, "1080p60", codec: "vp9", bitrate: 4_500_000, size: (1_920, 1_080)),
    video(itag: 308, "1440p60", codec: "vp9", bitrate: 13_000_000, size: (2_560, 1_440)),
    video(itag: 315, "2160p60", codec: "vp9", bitrate: 26_600_000, size: (3_840, 2_160)),
    video(itag: 336, "1440p60 HDR", codec: "vp09.02.51.10", bitrate: 15_000_000, size: (2_560, 1_440)),
    video(itag: 337, "2160p60 HDR", codec: "vp09.02.51.10", bitrate: 30_000_000, size: (3_840, 2_160)),
    video(itag: 701, "2160p60 HDR", codec: "av01.0.13M.10", bitrate: 20_000_000, size: (3_840, 2_160)),
  ]

  static func video(
    itag: Int,
    _ resolution: String,
    codec: String,
    bitrate: Int,
    size: (Int, Int)
  ) -> LivePlaybackVideoSource {
    LivePlaybackVideoSource(
      url: "", mimeType: codec.hasPrefix("vp") ? "video/webm" : "video/mp4", resolution: resolution, bitrate: bitrate,
      codec: codec, isVideoOnly: true, itag: itag, width: size.0, height: size.1, fps: 0, contentLength: 0,
      initStart: 0, initEnd: 0, indexStart: 0, indexEnd: 0, deliveryMethod: "sabr", manifestURL: nil
    )
  }

  static let audio = LivePlaybackAudioSource(
    url: "", mimeType: "audio/mp4", bitrate: 128_000, codec: "mp4a.40.2", quality: "medium", itag: 140,
    audioTrackID: nil, audioTrackName: nil, audioLocale: nil, isOriginal: true, contentLength: 0, initStart: 0,
    initEnd: 0, indexStart: 0, indexEnd: 0, deliveryMethod: "sabr", manifestURL: nil
  )

  static func stream(_ videos: [LivePlaybackVideoSource] = youtube4K, isLive: Bool = false) -> LivePlaybackStream {
    LivePlaybackStream(
      id: "abcdefghijk", title: "Fixture", uploaderName: "Channel", uploaderURL: "", uploaderAvatarURL: "",
      thumbnailURL: "", description: "", duration: 300, viewCount: 0, likeCount: 0, dislikeCount: 0, uploadDate: "",
      uploaded: -1, uploaderSubscriberCount: -1, uploaderVerified: false, publishedAt: nil, startPosition: 0,
      hlsURL: "", videoStreams: [], audioStreams: [audio], videoOnlyStreams: videos, subtitles: [], chapters: [],
      sponsorBlockSegments: [], relatedStreams: [], category: nil, isLive: isLive, isPostLive: false,
      isLiveContent: isLive
    )
  }
}
