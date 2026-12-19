import SwiftUI

struct TVPlaylistView: View {
  @StateObject private var model: LivePublicPlaylistViewModel
  @FocusState private var entryFocused: Bool
  @Environment(\.tvContentFocusRequest) private var focusRequest
  private let hidden: LiveHiddenVideos
  let onPlay: (TVQueueRequest) -> Void

  init(playlist: LivePlaylistResult, dependencies: AppDependencies, onPlay: @escaping (TVQueueRequest) -> Void) {
    _model = StateObject(wrappedValue: LivePublicPlaylistViewModel(playlist: playlist, service: dependencies.playlistsService))
    hidden = dependencies.hiddenVideos
    self.onPlay = onPlay
  }

  var body: some View {
    ZStack(alignment: .topLeading) {
      TVBackdrop(artwork: model.playlist.thumbnail ?? model.videos.first?.thumbnail, key: model.playlist.url)
      ScrollView(.vertical) {
        VStack(alignment: .leading, spacing: 40) {
          header
          switch model.state {
          case .idle, .loading:
            ProgressView().frame(maxWidth: .infinity).padding(.top, 80)
          case let .failed(message):
            TVScreenFailure(message: message) { Task { await model.reload() } }
          case .loaded:
            TVVideoGrid(videos: model.videos, isLoadingMore: model.isLoadingMore, columnCount: 3, cardWidth: 536, onOpen: { onPlay(model.queue(from: $0, hidden: hidden)) }) {
              Task { await model.loadMore() }
            }
          }
        }
        .padding(.top, 40)
        .padding(.bottom, 96)
      }
      .scrollClipDisabled()
      .tvReportsScroll()
    }
    .tvContentEdges()
    .background(TVPalette.ink.ignoresSafeArea())
    .defaultFocus($entryFocused, true)
    .onChange(of: focusRequest) { _, _ in entryFocused = true }
    .task { await model.prepare() }
  }

  private var header: some View {
    HStack(alignment: .center, spacing: 40) {
      VStack(alignment: .leading, spacing: 12) {
        Text(verbatim: model.playlist.title).font(TVType.display).foregroundStyle(TVPalette.textHigh).lineLimit(2)
        Text(verbatim: meta).font(TVType.meta).foregroundStyle(TVPalette.textMid).lineLimit(1)
      }
      .accessibilityElement(children: .combine)
      Spacer(minLength: 0)
      VStack(alignment: .trailing, spacing: 12) {
        HStack(spacing: 20) {
          TVPlaylistPlayButtons(
            isPreparing: model.isPreparingPlayback,
            onPlay: { onPlay(model.queue(hidden: hidden)) },
            onShuffle: { Task { if let queue = await model.shuffledQueue(hidden: hidden) { onPlay(queue) } } }
          )
          .disabled(model.videos.isEmpty)
          let saved = model.savedID != nil
          Button { Task { await model.toggleSaved() } } label: {
            Label(saved ? "Saved" : "Save", systemImage: saved ? "bookmark.fill" : "bookmark")
          }
          .buttonStyle(.tvPill)
          .focused($entryFocused)
        }
        if let error = model.errorMessage {
          Text(verbatim: error).font(TVType.meta).foregroundStyle(TVPalette.accent).lineLimit(2).frame(width: 480, alignment: .trailing)
        }
      }
      .fixedSize()
    }
    .padding(.horizontal, TVDimens.safeStart)
    .focusSection()
  }

  private var meta: String {
    let count = model.playlist.streamCount > 0 ? String(localized: "\(model.playlist.streamCount) videos") : ""
    return [model.playlist.uploaderName, count].filter { !$0.isEmpty }.joined(separator: " · ")
  }
}
