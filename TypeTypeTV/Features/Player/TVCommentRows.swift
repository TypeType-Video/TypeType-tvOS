import SwiftUI

struct TVCommentRows: View {
  @ObservedObject var comments: LiveCommentsViewModel
  @ObservedObject var translations: LiveCommentTranslations
  @ObservedObject var threads: LiveCommentThreads
  @ObservedObject var voice: LiveCommentVoicePlayer
  @FocusState private var focused: String?

  private static let prefetch = 3

  var body: some View {
    Group {
      switch comments.state {
      case .idle, .loading:
        status("Loading comments", systemImage: "ellipsis") {}
      case let .failed(message):
        status(LocalizedStringKey(message), systemImage: "arrow.clockwise") { Task { await comments.reload() } }
      case .hidden, .disabled:
        status("No comments to show for this video", systemImage: "text.bubble") {}
      case .loaded where comments.comments.isEmpty:
        status("No comments to show for this video", systemImage: "text.bubble") {}
      case .loaded:
        ForEach(Array(comments.comments.enumerated()), id: \.element.id) { index, comment in
          card(comment, reply: false, repliesOpen: threads.thread(for: comment).isVisible) {
            Task { await threads.toggle(comment) }
          }
          .focused($focused, equals: comment.id)
          .onAppear {
            if index >= comments.comments.count - Self.prefetch { Task { await comments.loadMore() } }
          }
          voiceRow(of: comment)
          replies(of: comment)
        }
        if comments.isLoadingMore { ProgressView().padding(.vertical, 12) }
      }
    }
    .task {
      await comments.prepare()
      focused = comments.comments.first?.id
    }
    .onDisappear { voice.stop() }
  }

  @ViewBuilder
  private func voiceRow(of comment: LiveCommentItem) -> some View {
    if let reply = comment.voiceReply, reply.canPlay {
      let phase = voice.phase(for: comment)
      status(phase == .playing ? "Pause the voice reply" : phase == .failed ? "The voice reply could not be played." : "Play the voice reply",
             systemImage: phase == .playing ? "pause.circle.fill" : phase == .loading ? "ellipsis" : "play.circle.fill",
             indent: true) { voice.toggle(comment) }
    }
  }

  @ViewBuilder
  private func replies(of comment: LiveCommentItem) -> some View {
    let thread = threads.thread(for: comment)
    if thread.isVisible || thread.isLoading || thread.errorMessage != nil {
      ForEach(thread.replies) { reply in
        card(reply, reply: true, repliesOpen: false) {}.padding(.leading, 28)
      }
      if thread.isLoading {
        status("Loading the replies", systemImage: "ellipsis", indent: true) {}
      } else if thread.errorMessage != nil {
        status(thread.replies.isEmpty ? "Could not load the replies. Press OK to try again."
               : "Could not load more replies. Press OK to try again.", systemImage: "arrow.clockwise", indent: true) {
          Task { await thread.replies.isEmpty ? threads.toggle(comment) : threads.loadMore(comment) }
        }
      } else {
        if thread.nextPage?.isEmpty == false {
          status("Show more replies", systemImage: "chevron.down", indent: true) { Task { await threads.loadMore(comment) } }
        }
        status("Hide the replies", systemImage: "chevron.up", indent: true) {
          Task {
            await threads.toggle(comment)
            focused = comment.id
          }
        }
      }
    }
  }

  private func card(
    _ comment: LiveCommentItem, reply: Bool, repliesOpen: Bool, onSelect: @escaping () -> Void
  ) -> some View {
    TVCommentCard(
      comment: comment, text: translations.text(of: comment), translation: translations.state(of: comment),
      reply: reply, repliesOpen: repliesOpen, onSelect: onSelect,
      onTranslate: comments.translatesOnInstance && translations.offers(comment) ? { translate(comment) } : nil
    )
  }

  private func translate(_ comment: LiveCommentItem) {
    translations.toggle(comment)
    Task { await comments.translateOnInstance() }
  }

  private func status(
    _ text: LocalizedStringKey, systemImage: String, indent: Bool = false, action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      Label(text, systemImage: systemImage).font(TVType.title).frame(maxWidth: .infinity, alignment: .leading)
    }
    .buttonStyle(TVReadingRowStyle())
    .padding(.leading, indent ? 28 : 0)
  }
}

struct TVReadingRowStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    TVReadingRowLabel(configuration: configuration)
  }
}

private struct TVReadingRowLabel: View {
  let configuration: ButtonStyleConfiguration
  @Environment(\.isFocused) private var isFocused

  var body: some View {
    configuration.label
      .foregroundStyle(TVPalette.textHigh)
      .padding(.leading, 24).padding(.trailing, 20).padding(.vertical, 16)
      .background(isFocused ? TVPalette.surfaceRaised : TVPalette.ink.opacity(0.6))
      .overlay(alignment: .leading) { Rectangle().fill(isFocused ? TVPalette.accent : .clear).frame(width: 6) }
      .clipShape(RoundedRectangle(cornerRadius: TVDimens.panelRadius))
      .scaleEffect(isFocused ? 1.01 : 1)
      .animation(.easeOut(duration: 0.14), value: isFocused)
  }
}
