import SwiftUI

struct LiveVideoRemoval {
  let title: LocalizedStringKey
  var systemImage = "trash"
  var role: ButtonRole? = .destructive
  let action: () -> Void
}

struct LiveVideoQuickActionsModifier: ViewModifier {
  @StateObject var viewModel: LiveVideoQuickActionsViewModel
  @State var presentsDownload = false
  @State var presentsPlaylists = false
  @State var presentsTVs = false
  @State var presentsShareChoice = false
  @State var shareSheetURL: URL?
  @ObservedObject var deArrowStore: LiveDeArrowStore
  @ObservedObject var playbackCoordinator: LivePlaybackCoordinator
  let dependencies: AppDependencies
  let onOpenChannel: (() -> Void)?
  let removal: LiveVideoRemoval?
  let onNotInterested: (() -> Void)?

  init(
    video: LiveVideoItem,
    dependencies: AppDependencies,
    onOpenChannel: (() -> Void)?,
    removal: LiveVideoRemoval?,
    onNotInterested: (() -> Void)?
  ) {
    self.dependencies = dependencies
    deArrowStore = dependencies.deArrowStore
    playbackCoordinator = dependencies.playbackCoordinator
    _viewModel = StateObject(
      wrappedValue: LiveVideoQuickActionsViewModel(
        video: video,
        dependencies: dependencies
      )
    )
    self.onOpenChannel = onOpenChannel
    self.removal = removal
    self.onNotInterested = onNotInterested
  }

  func body(content: Content) -> some View {
    content
      .environment(
        \.liveQuickActionsMenu,
        AnyView(
          quickActions
            .task {
              async let actions: Void = viewModel.prepare()
              async let branding: Void = deArrowStore.prepare(
                viewModel.video
              )
              _ = await (actions, branding)
            }
        )
      )
      .sheet(isPresented: $presentsPlaylists) {
        LivePlaylistPickerSheet(video: viewModel.video, service: dependencies.playlistsService)
      }
      .sheet(isPresented: $presentsTVs) {
        LivePlayOnTVSheet(video: viewModel.video, toasts: dependencies.toasts) { playbackCoordinator.controller?.pause() }
      }
      .sheet(isPresented: $presentsDownload) {
        LiveDownloadSheet(
          video: viewModel.video,
          dependencies: dependencies
        )
      }
      .popover(
        isPresented: $presentsShareChoice,
        attachmentAnchor: .point(.init(x: 0.5, y: 1.0)),
        arrowEdge: .top
      ) {
        LiveShareChoiceCard(
          hasOriginal: LiveShareURLBuilder.original(
            sourceURL: viewModel.video.url
          ) != nil,
          onTypeType: {
            shareSheetURL = LiveShareURLBuilder.video(
              serverURL: dependencies.serverStore.selectedServer()?.baseURL,
              sourceURL: viewModel.video.url
            )
          },
          onOriginal: {
            shareSheetURL = LiveShareURLBuilder.original(
              sourceURL: viewModel.video.url
            )
          },
          onCancel: { presentsShareChoice = false }
        )
      }
      .sheet(isPresented: shareSheetBinding) {
        if let shareSheetURL {
          LiveShareActivityView(url: shareSheetURL)
        }
      }
  }

  private var shareSheetBinding: Binding<Bool> {
    Binding(
      get: { shareSheetURL != nil },
      set: { if !$0 { shareSheetURL = nil } }
    )
  }
}

extension EnvironmentValues {
  var liveQuickActionsMenu: AnyView? {
    get { self[LiveQuickActionsMenuKey.self] }
    set { self[LiveQuickActionsMenuKey.self] = newValue }
  }
}

extension View {
  func liveVideoQuickActions(
    video: LiveVideoItem,
    dependencies: AppDependencies,
    onOpenChannel: (() -> Void)? = nil,
    removal: LiveVideoRemoval? = nil,
    onNotInterested: (() -> Void)? = nil
  ) -> some View {
    modifier(
      LiveVideoQuickActionsModifier(
        video: video,
        dependencies: dependencies,
        onOpenChannel: onOpenChannel,
        removal: removal,
        onNotInterested: onNotInterested
      )
    )
  }
}
