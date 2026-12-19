import SwiftUI

struct LiveCommentText: View {
  let comment: LiveCommentItem
  let font: Font
  @ObservedObject var translations: LiveCommentTranslations
  let onSeekTimestamp: (Double) -> Void
  let onOpenURL: (URL) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      InteractiveText(
        text: translations.text(of: comment),
        font: font,
        lineLimit: nil,
        onSeekTimestamp: onSeekTimestamp,
        onOpenURL: onOpenURL
      )
      .foregroundStyle(.primary)
      if let state = translations.state(of: comment) {
        LiveCommentTranslationNote(state: state) { translations.toggle(comment) }
      }
    }
    .contentShape(Rectangle())
    .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 10, style: .continuous))
    .contextMenu { LiveCommentMenu(comment: comment, translations: translations) }
  }
}

private struct LiveCommentMenu: View {
  let comment: LiveCommentItem
  @ObservedObject var translations: LiveCommentTranslations

  var body: some View {
    if case .translated = translations.state(of: comment) {
      Button { translations.toggle(comment) } label: {
        Label("Show original", systemImage: "arrow.uturn.backward")
      }
    } else if LiveCommentTranslationModifier.isSupported, translations.offers(comment) {
      Button { translations.toggle(comment) } label: {
        Label("Translate", systemImage: "translate")
      }
    }
    Button { UIPasteboard.general.string = translations.text(of: comment) } label: {
      Label("Copy", systemImage: "doc.on.doc")
    }
  }
}

private struct LiveCommentTranslationNote: View {
  let state: LiveCommentTranslations.State
  let onShowOriginal: () -> Void

  var body: some View {
    Group {
      switch state {
      case .loading:
        HStack(spacing: 6) {
          ProgressView().controlSize(.mini)
          Text("Translating…")
        }
      case .translated:
        Button("Show original", action: onShowOriginal)
          .fontWeight(.semibold)
          .accessibilityHint("This comment was translated on this device.")
      case .sameLanguage:
        Text("Already in your language")
      case .failed:
        Text("Could not translate this comment")
      }
    }
    .font(.caption)
    .foregroundStyle(.secondary)
  }
}
