import SwiftUI

struct TVPlayerFailure: View {
  let message: String
  let block: LiveVideoBlock?
  let connectURL: URL?
  let secondsToNext: Int?
  let onRetry: () -> Void
  let onNext: () -> Void
  let onStay: () -> Void
  let onClose: () -> Void
  @FocusState private var focused: Bool

  var body: some View {
    VStack(spacing: 40) {
      if let code {
        HStack(spacing: 56) {
          TVQRCode(text: code.url.absoluteString, size: 340)
            .accessibilityLabel(Text(code.label))
          VStack(alignment: .leading, spacing: 20) {
            Text(verbatim: message).font(TVType.headline).foregroundStyle(TVPalette.textHigh)
            Text(code.label).font(TVType.body).foregroundStyle(TVPalette.textMid)
            nextLine
          }
          .frame(maxWidth: 860, alignment: .leading)
        }
      } else {
        Text(verbatim: message).font(TVType.body).foregroundStyle(TVPalette.textHigh).multilineTextAlignment(.center)
          .frame(maxWidth: 1100)
        nextLine
      }
      HStack(spacing: 24) {
        if secondsToNext != nil {
          Button("Play now", action: onNext).buttonStyle(.tvPillEmphasized).focused($focused)
          Button("Stay here", action: onStay).buttonStyle(.tvPill)
        } else if block?.offersRetry ?? true {
          Button("Try again", action: onRetry).buttonStyle(.tvPillEmphasized).focused($focused)
          Button("Close", action: onClose).buttonStyle(.tvPill)
        } else {
          Button("Close", action: onClose).buttonStyle(.tvPillEmphasized).focused($focused)
        }
      }
      .focusSection()
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.black.opacity(0.85).ignoresSafeArea())
    .onAppear { Task { focused = true } }
    .onChange(of: secondsToNext == nil) { _, _ in Task { focused = true } }
  }

  @ViewBuilder
  private var nextLine: some View {
    if let secondsToNext {
      Text("Next video in \(secondsToNext)s").font(TVType.body).monospacedDigit().foregroundStyle(TVPalette.textHigh)
    }
  }

  private var code: (url: URL, label: LocalizedStringKey)? {
    guard let block, let youtube = block.youtubeURL else { return nil }
    if block.needsYouTubeAccount, let connectURL {
      return (connectURL, "Scan this code to connect a YouTube account to this instance, then try again.")
    }
    return (youtube, "Scan this code to watch the video on YouTube.")
  }
}
