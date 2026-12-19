import SwiftUI

extension LiveVideoQuickActionsModifier {
  @ViewBuilder
  var quickActions: some View {
    if playbackCoordinator.hasActivePlayback,
      playbackCoordinator.currentVideo?.url != viewModel.video.url {
      playbackQueueActions
      Divider()
    }

    LiveReactionMenuButtons(reaction: viewModel.reaction, offersDislike: viewModel.offersDislike) { reaction in
      Task { await viewModel.toggle(reaction) }
    }

    Button {
      Task { await viewModel.toggleWatchLater() }
    } label: {
      Label(
        viewModel.isInWatchLater
          ? "Remove from Watch later"
          : "Add to Watch later",
        systemImage: viewModel.isInWatchLater
          ? "clock.arrow.circlepath"
          : "clock"
      )
    }

    Button {
      presentsPlaylists = true
    } label: {
      Label("Save to playlist", systemImage: "rectangle.stack.badge.plus")
    }

    LivePlayOnTVButton(video: viewModel.video) { presentsTVs = true }

    Button {
      Task { await viewModel.toggleWatched() }
    } label: {
      Label(
        viewModel.isWatched ? "Mark as unwatched" : "Mark as watched",
        systemImage: viewModel.isWatched
          ? "eye.slash"
          : "checkmark.circle"
      )
    }

    Button {
      presentsDownload = true
    } label: {
      Label("Download", systemImage: "arrow.down.circle")
    }

    if let removal {
      Button(role: removal.role, action: removal.action) {
        Label(removal.title, systemImage: removal.systemImage)
      }
    }

    if LiveShareURLBuilder.video(
      serverURL: dependencies.serverStore.selectedServer()?.baseURL,
      sourceURL: viewModel.video.url
    ) != nil {
      // The popover tears down its content on tap: the dialog and share sheet live on the modifier body.
      Button {
        presentsShareChoice = true
      } label: {
        Label("Share", systemImage: "square.and.arrow.up")
      }
    }

    if let onOpenChannel, !viewModel.video.uploaderURL.isEmpty {
      Button(action: onOpenChannel) {
        Label("Open channel", systemImage: "person.crop.circle")
      }
    }

    Divider()
    if let onNotInterested {
      Button(action: onNotInterested) {
        Label("Not interested", systemImage: "minus.circle")
      }
      .accessibilityHint("Removes this video from your recommendations")
    }
    blockingActions
  }

  @ViewBuilder
  private var playbackQueueActions: some View {
    Button {
      presentQueueResult(
        playbackCoordinator.enqueue(
          viewModel.video,
          playNext: true
        )
      )
    } label: {
      Label("Play next", systemImage: "text.insert")
    }

    if playbackCoordinator.isQueued(viewModel.video) {
      Button {
        playbackCoordinator.remove(viewModel.video)
        viewModel.presentMessage("Removed from playback queue")
      } label: {
        Label(
          "Remove from queue",
          systemImage: "text.badge.minus"
        )
      }
    } else {
      Button {
        presentQueueResult(
          playbackCoordinator.enqueue(
            viewModel.video,
            playNext: false
          )
        )
      } label: {
        Label("Add to queue", systemImage: "text.badge.plus")
      }
    }
  }

  @ViewBuilder
  private var blockingActions: some View {
    Button(role: .destructive) {
      Task { await viewModel.blockVideo() }
    } label: {
      Label("Block video", systemImage: "hand.raised.slash")
    }

    if !viewModel.video.uploaderURL.isEmpty {
      Button(role: .destructive) {
        Task { await viewModel.blockChannel() }
      } label: {
        Label(
          "Block channel",
          systemImage: "person.crop.circle.badge.xmark"
        )
      }
    }
  }
}
