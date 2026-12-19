import SwiftUI

struct TVHomeLoaded: View {
  let home: LiveShelfHome
  let services: LiveServiceSelection
  @ObservedObject var hidden: LiveHiddenVideos
  @ObservedObject var preview: LivePreviewPlayer
  @StateObject private var hold = TVHiddenPlaceHold()
  @Environment(\.tvVideoMenuShown) private var menuShown
  let previewsAllowed: Bool
  let refreshing: Bool
  let onRefresh: () -> Void
  @AppStorage(TVDeviceSetting.videoPreviewsKey) private var previewsOn = true
  let onOpen: (LiveVideoItem) -> Void
  let onPlay: (LiveVideoItem) -> Void
  @State private var heroIndex = 0
  @State private var focusedCard: LiveVideoItem?
  @State private var backdrop: LiveVideoItem?

  private static let rotation: Duration = .seconds(9)

  private var placeLists: [LiveHiddenPlace: [LiveVideoItem]] {
    home.shelves.reduce(into: [:]) { lists, shelf in
      if let place = LiveHiddenPlace(shelfID: shelf.id) { lists[place] = shelf.videos }
    }
  }

  private var visibleShelves: [LiveHomeShelf] {
    home.shelves.compactMap { shelf in
      if shelf.videos.isEmpty { return shelf }
      let place = LiveHiddenPlace(shelfID: shelf.id)
      let videos = place.map { hold.visible(shelf.videos, in: $0, hidden: hidden) } ?? hidden.visible(shelf.videos)
      return videos.isEmpty ? nil : LiveHomeShelf(id: shelf.id, title: shelf.title, videos: videos, progress: shelf.progress)
    }
  }
  private static let backdropSettle: Duration = .milliseconds(260)
  private static let previewDelay: Duration = .seconds(2)

  var body: some View {
    let hero = home.featured[min(heroIndex, home.featured.count - 1)]
    ZStack(alignment: .topLeading) {
      TVBackdrop(video: backdrop ?? hero, preview: preview.playback, previewShowing: preview.showsFrames)
      ScrollView(.vertical) {
        LazyVStack(alignment: .leading, spacing: 52) {
          TVHeroBlock(
            video: hero,
            index: heroIndex,
            count: home.featured.count,
            onPlay: { onPlay(hero) },
            onOpen: { onOpen(hero) },
            onFocus: { focusedCard = nil },
            refreshing: refreshing,
            onRefresh: onRefresh,
            services: services
          )
          .padding(.top, 60)
          ForEach(visibleShelves) { shelf in
            if shelf.videos.isEmpty {
              TVPreparingShelf(title: shelf.title)
            } else {
              TVShelfRow(shelf: shelf, onOpen: onOpen, onFocusVideo: { focusedCard = $0 })
                .environment(\.tvFocusTarget, hold.focusTarget(in: LiveHiddenPlace(shelfID: shelf.id)))
            }
          }
        }
        .padding(.bottom, 112)
      }
      .scrollClipDisabled()
      .tvReportsScroll()
    }
    .task(id: focusedCard == nil && !preview.showsFrames) {
      guard focusedCard == nil, !preview.showsFrames, home.featured.count > 1 else { return }
      while (try? await Task.sleep(for: Self.rotation)) != nil {
        heroIndex = (heroIndex + 1) % home.featured.count
      }
    }
    .task(id: focusedCard?.canonicalID ?? hero.canonicalID) {
      if focusedCard != nil, (try? await Task.sleep(for: Self.backdropSettle)) == nil { return }
      backdrop = focusedCard ?? hero
    }
    .environment(\.tvHomePreviews, previewsAllowed && previewsOn)
    .task(id: PreviewKey(video: (backdrop ?? hero).canonicalID, allowed: previewsAllowed && previewsOn)) {
      preview.stop()
      guard previewsAllowed, previewsOn, (try? await Task.sleep(for: Self.previewDelay)) != nil else { return }
      preview.show(backdrop ?? hero)
    }
    .onDisappear { preview.stop() }
    .onChange(of: menuShown) { _, shown in hold.menuChanged(shown, hidden: hidden, lists: placeLists) }
  }
}

private struct PreviewKey: Hashable {
  let video: String
  let allowed: Bool
}
