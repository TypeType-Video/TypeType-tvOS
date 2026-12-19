import SwiftUI

struct LiveLibraryView: View {
  @Environment(\.themePalette) var palette
  @Environment(\.horizontalSizeClass) private var sizeClass
  @EnvironmentObject var layout: LiveLibraryLayoutStore
  @ObservedObject var coordinator: RootCoordinator
  @Binding var section: LiveLibrarySection
  @StateObject var historyModel: LiveHistoryViewModel
  @StateObject var favoritesModel: LiveCollectionViewModel
  @StateObject var watchLaterModel: LiveCollectionViewModel
  @State var historyConfirmsClear = false
  @State var createsPlaylist = false
  @State var editsSections = false

  init(coordinator: RootCoordinator, section: Binding<LiveLibrarySection>) {
    self.coordinator = coordinator
    _section = section
    _historyModel = StateObject(
      wrappedValue: LiveHistoryViewModel(
        service: coordinator.dependencies.historyService,
        watchProgress: coordinator.dependencies.watchProgress
      )
    )
    _favoritesModel = StateObject(
      wrappedValue: LiveCollectionViewModel(
        kind: .favorites,
        service: coordinator.dependencies.libraryService,
        reactions: coordinator.dependencies.videoReactions
      )
    )
    _watchLaterModel = StateObject(
      wrappedValue: LiveCollectionViewModel(
        kind: .watchLater,
        service: coordinator.dependencies.libraryService
      )
    )
  }

  private var pager: some View {
    ScrollView(.horizontal) {
      HStack(spacing: 0) {
        ForEach(layout.visibleSections) { page in
          sectionContent(page)
            .containerRelativeFrame(.horizontal)
            .id(page)
        }
      }
      .scrollTargetLayout()
    }
    .liveLibrarySectionPosition(section, in: layout.visibleSections) { section = $0 }
    .scrollTargetBehavior(.viewAligned)
    .scrollIndicators(.hidden)
  }

  var body: some View {
    Group {
      if sizeClass == .regular {
        splitLayout
      } else {
        pagedLayout
      }
    }
    .sheet(isPresented: $editsSections) {
      LiveLibraryLayoutSheet(detents: sizeClass == .regular ? [.large] : [.fraction(0.7), .large])
    }
    .accessibilityIdentifier("live.library.screen")
  }

  private var pagedLayout: some View {
    NavigationStack {
      pager
        // A page that does not scroll stops above the tab bar: without this the system background shows below it.
        .background(LiveThemeBackground().ignoresSafeArea())
    }
    .environment(
      \.librarySectionContext,
      LiveLibrarySectionContext(value: section, sections: layout.visibleSections, binding: $section)
    )
    .safeAreaInset(edge: .top, spacing: 0) {
      HStack(spacing: 6) {
        LiveLibrarySectionStrip(selection: $section, sections: layout.visibleSections) { editsSections = true }
        sectionAction
          .frame(width: 48, height: 44)
          .font(.title3.weight(.semibold))
          .foregroundStyle(Color.primary)
          .modifier(LiveLibraryActionGlass())
      }
      .padding(.horizontal, 16)
      .background(palette.background)
    }
  }

  @ViewBuilder
  func sectionContent(
    _ section: LiveLibrarySection
  ) -> some View {
    switch section {
    case .history:
      LiveHistoryView(
        coordinator: coordinator,
        viewModel: historyModel,
        isActive: self.section == .history
      )
    case .favorites:
      LiveCollectionView(
        viewModel: favoritesModel,
        dependencies: coordinator.dependencies
      )
    case .watchLater:
      LiveCollectionView(
        viewModel: watchLaterModel,
        dependencies: coordinator.dependencies
      )
    case .playlists:
      LivePlaylistsView(
        coordinator: coordinator,
        requestedCollection: .constant(nil),
        createsPlaylist: $createsPlaylist
      )
    case .downloads:
      LiveDownloadsView(
        dependencies: coordinator.dependencies,
        center: coordinator.dependencies.downloadCenter
      )
    }
  }
}
