import SwiftUI

struct TVCommentCard: View {
  let comment: LiveCommentItem
  let text: String
  let translation: LiveCommentTranslations.State?
  let reply: Bool
  let repliesOpen: Bool
  let onSelect: () -> Void
  let onTranslate: (() -> Void)?

  var body: some View {
    let canOpen = !reply && comment.repliesPage?.isEmpty == false
    Button(action: onSelect) {
      VStack(alignment: .leading, spacing: 10) {
        HStack(spacing: 14) {
          ZStack {
            Circle().fill(TVPalette.surfaceRaised)
            Text(verbatim: String(comment.author.prefix(1)).uppercased()).font(TVType.label)
            TVRemoteImage(url: comment.authorAvatar).clipShape(Circle())
          }
          .frame(width: reply ? 40 : 48, height: reply ? 40 : 48)
          Text(verbatim: comment.author).font(TVType.title).lineLimit(1)
          Text(verbatim: comment.publishedDisplay).font(TVType.meta).foregroundStyle(TVPalette.textMid).lineLimit(1)
          Spacer(minLength: 0)
          if comment.isPinned { Image(systemName: "pin.fill").foregroundStyle(TVPalette.accentSoft) }
          if comment.isHeartedByUploader { Image(systemName: "heart.fill").foregroundStyle(TVPalette.accent) }
        }
        Text(verbatim: text).font(TVType.body).lineLimit(reply ? 6 : 8)
        if let note { Text(note).font(TVType.meta).foregroundStyle(TVPalette.accentSoft) }
        if let url = LiveImageURLResolver.resolve(comment.image?.url) {
          TVRemoteImage(url: url).frame(width: 360, height: 220).clipShape(RoundedRectangle(cornerRadius: 12))
        }
        if let transcript = comment.voiceReply?.transcript, !transcript.isEmpty {
          Text(verbatim: transcript).font(TVType.meta).foregroundStyle(TVPalette.textMid).lineLimit(3)
        }
        HStack(spacing: 20) {
          if comment.likeCount > 0 { Text("\(comment.textualLikeCount) likes") }
          if !reply, comment.replyCount > 0 {
            Text(comment.replyCount == 1 ? "\(comment.replyCount) reply" : "\(comment.replyCount) replies")
          }
          if canOpen { Image(systemName: repliesOpen ? "chevron.up" : "chevron.down").foregroundStyle(TVPalette.accentSoft) }
        }
        .font(TVType.meta)
        .foregroundStyle(TVPalette.textMid)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .buttonStyle(TVReadingRowStyle())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: "\(comment.author): \(text)"))
    .contextMenu {
      if let onTranslate {
        Button(action: onTranslate) {
          if case .translated = translation {
            Label("Show original", systemImage: "arrow.uturn.backward")
          } else {
            Label("Translate", systemImage: "translate")
          }
        }
      }
    }
    .accessibilityHint(canOpen && !repliesOpen ? Text("Press OK to show the replies.") : Text(verbatim: ""))
  }

  private var note: LocalizedStringKey? {
    switch translation {
    case .loading: "Translating…"
    case .translated: "Translated by Google"
    case .sameLanguage: "Already in your language"
    case .failed: "Could not translate this comment"
    case nil: nil
    }
  }
}
