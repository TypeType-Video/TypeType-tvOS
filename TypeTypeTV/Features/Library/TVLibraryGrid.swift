import SwiftUI

struct TVLibraryGrid: View {
  let videos: [LiveVideoItem]
  var progress: [String: Double] = [:]
  let isLoading: Bool
  let failure: String?
  var isLoadingMore = false
  let onOpen: (LiveVideoItem) -> Void
  var onNearEnd: () -> Void = {}
  let onRetry: () -> Void

  private let columns = Array(repeating: GridItem(.fixed(360), spacing: 36, alignment: .top), count: 3)

  var body: some View {
    if isLoading {
      ProgressView().frame(maxWidth: .infinity).padding(.top, 120)
    } else if let failure, videos.isEmpty {
      TVScreenFailure(message: failure, onRetry: onRetry)
    } else if videos.isEmpty {
      VStack(spacing: 16) {
        Text("Nothing here yet").font(TVType.title).foregroundStyle(TVPalette.textHigh)
        Text("Videos you save or watch show up here.").font(TVType.body).foregroundStyle(TVPalette.textMid)
      }
      .frame(maxWidth: .infinity)
      .padding(.top, 160)
    } else {
      VStack(alignment: .leading, spacing: 24) {
        Text("\(videos.count) videos").font(TVType.label).tracking(1.2).foregroundStyle(TVPalette.textMid)
        grid
      }
    }
  }

  private var grid: some View {
    Group {
      LazyVGrid(columns: columns, alignment: .leading, spacing: 56) {
        ForEach(Array(videos.enumerated()), id: \.element.canonicalID) { index, video in
          TVVideoCard(video: video, progress: progress[video.canonicalID], width: 360, onOpen: { onOpen(video) })
            .onAppear { if index >= videos.count - 4 { onNearEnd() } }
        }
      }
      .focusSection()
      if isLoadingMore { ProgressView().frame(maxWidth: .infinity) }
    }
  }
}
