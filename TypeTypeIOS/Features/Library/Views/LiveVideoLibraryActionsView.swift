import SwiftUI

struct LiveVideoLibraryActionsView: View {
  @Environment(\.themePalette) private var palette
  @StateObject private var viewModel: LiveVideoLibraryActionsViewModel
  let video: LiveVideoItem
  let dependencies: AppDependencies
  @State private var createsPlaylist = false
  @Environment(\.liveWatchExtrasEnabled) private var extrasEnabled
  @State private var presentsDownload = false
  @ObservedObject private var playbackCoordinator: LivePlaybackCoordinator

  init(video: LiveVideoItem, dependencies: AppDependencies) {
    self.video = video
    self.dependencies = dependencies
    playbackCoordinator = dependencies.playbackCoordinator
    _viewModel = StateObject(
      wrappedValue: LiveVideoLibraryActionsViewModel(
        video: video,
        library: dependencies.libraryService,
        reactions: dependencies.videoReactions,
        playlistService: dependencies.playlistsService
      )
    )
  }

  var body: some View {
    // Fixed 44 pt buttons: wider gaps overflow a 375 pt screen.
    ViewThatFits(in: .horizontal) {
      actionsRow(spacing: 18)
      actionsRow(spacing: 10)
      actionsRow(spacing: 4)
      ScrollView(.horizontal, showsIndicators: false) { actionsRow(spacing: 8) }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .disabled(viewModel.isBusy || video.title.isEmpty)
    .sensoryFeedback(.selection, trigger: viewModel.reaction) { _, _ in !viewModel.isLoading }
    .sheet(isPresented: $createsPlaylist) {
      LivePlaylistEditorSheet(
        title: "New playlist",
        actionTitle: "Create"
      ) { name, description in
        Task {
          if await viewModel.createPlaylist(
            name: name,
            description: description
          ) {
            createsPlaylist = false
          }
        }
      }
    }
    .sheet(isPresented: $presentsDownload) {
      LiveDownloadSheet(video: video, dependencies: dependencies)
    }
    .alert("Library", isPresented: errorBinding) {
      Button("OK") { viewModel.dismissError() }
    } message: {
      Text(viewModel.errorMessage ?? "")
    }
    .task(id: extrasEnabled) {
      guard extrasEnabled else { return }
      await viewModel.prepare()
    }
    .accessibilityIdentifier("live.video.library-actions")
  }

  private var playlistMenu: some View {
    Menu {
      if viewModel.playlists.isEmpty {
        Text("No custom playlists")
      } else {
        ForEach(viewModel.playlists) { playlist in
          Button {
            Task { await viewModel.toggle(playlist) }
          } label: {
            Label(
              playlist.name,
              systemImage: viewModel.contains(playlist)
                ? "checkmark.circle.fill"
                : "circle"
            )
          }
        }
      }
      Divider()
      Button("New playlist...", systemImage: "plus") {
        createsPlaylist = true
      }
    } label: {
      iconLabel("rectangle.stack.badge.plus", isActive: false)
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Save to playlist")
    .accessibilityIdentifier("live.video.save-playlist")
  }

  private func actionsRow(spacing: CGFloat) -> some View {
    HStack(spacing: spacing) {
      iconButton(
        systemImage: viewModel.reaction == .like ? "hand.thumbsup.fill" : "hand.thumbsup",
        label: viewModel.reaction == .like ? "Liked" : "Like",
        isActive: viewModel.reaction == .like
      ) {
        Task { await viewModel.toggle(.like) }
      }
      .accessibilityIdentifier("live.video.like")

      if viewModel.offersDislike {
        iconButton(
          systemImage: viewModel.reaction == .dislike ? "hand.thumbsdown.fill" : "hand.thumbsdown",
          label: viewModel.reaction == .dislike ? "Disliked" : "Dislike",
          isActive: viewModel.reaction == .dislike
        ) {
          Task { await viewModel.toggle(.dislike) }
        }
        .accessibilityIdentifier("live.video.dislike")
      }

      iconButton(
        systemImage: viewModel.isInWatchLater
          ? "clock.badge.checkmark"
          : "clock",
        label: viewModel.isInWatchLater ? "Saved for later" : "Watch later",
        isActive: viewModel.isInWatchLater
      ) {
        Task { await viewModel.toggleWatchLater() }
      }
      .accessibilityIdentifier("live.video.watch-later")

      playlistMenu

      LivePlayOnTVMenu(video: video, iconOnly: true) { playbackCoordinator.controller?.pause() }

      if let shareURL {
        LiveShareAsLinkButton(
          typeTypeURL: shareURL,
          originalURL: LiveShareURLBuilder.original(
            sourceURL: video.url
          )
        ) {
          iconLabel("square.and.arrow.up", isActive: false)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Share")
        .accessibilityIdentifier("live.video.share")
      }

      iconButton(
        systemImage: "arrow.down.circle",
        label: "Download",
        isActive: false
      ) {
        presentsDownload = true
      }
      .accessibilityIdentifier("live.video.download")

      LivePlaybackSleepTimerMenu(coordinator: playbackCoordinator) {
        iconLabel("timer", isActive: playbackCoordinator.sleepTimer.isActive)
      }
      .accessibilityLabel("Sleep timer")
      .accessibilityIdentifier("live.video.sleep-timer")
    }
  }

  private func iconButton(
    systemImage: String,
    label: LocalizedStringKey,
    isActive: Bool,
    action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      iconLabel(systemImage, isActive: isActive)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label)
    .accessibilityAddTraits(isActive ? .isSelected : [])
  }

  private func iconLabel(
    _ systemImage: String,
    isActive: Bool
  ) -> some View {
    Image(systemName: systemImage)
      .font(.title3.weight(.regular))
      .foregroundStyle(isActive ? Color.white : .primary)
      .frame(width: 44, height: 44)
      .background {
        if #available(iOS 26.0, *) {
          Circle()
            .fill(
              (isActive ? palette.accent : palette.rowBackground)
                .opacity(isActive ? 0.32 : 0.55)
            )
            .brightness(0.12)
            .glassEffect(
              .regular.tint(
                isActive ? palette.accent : palette.rowBackground
              ),
              in: .circle
            )
        } else {
          Circle().fill(
            isActive
              ? palette.accent.opacity(0.16)
              : palette.elevatedSurface
          )
          .overlay(
            Circle().strokeBorder(
              isActive
                ? palette.accent.opacity(0.35)
                : Color.primary.opacity(0.14),
              lineWidth: 1
            )
          )
        }
      }
  }

  private var shareURL: URL? {
    LiveShareURLBuilder.video(
      serverURL: dependencies.serverStore.selectedServer()?.baseURL,
      sourceURL: video.url
    )
  }

  private var errorBinding: Binding<Bool> {
    Binding(
      get: { viewModel.errorMessage != nil },
      set: { if !$0 { viewModel.dismissError() } }
    )
  }
}
