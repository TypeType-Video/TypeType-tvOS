import SwiftUI

struct LiveReactionMenuButtons: View {
  let reaction: LiveVideoReaction?
  let offersDislike: Bool
  let onToggle: (LiveVideoReaction) -> Void

  var body: some View {
    let liked = reaction == .like
    Button { onToggle(.like) } label: {
      Label(liked ? "Remove like" : "Like", systemImage: liked ? "hand.thumbsup.fill" : "hand.thumbsup")
    }
    if offersDislike {
      let disliked = reaction == .dislike
      Button { onToggle(.dislike) } label: {
        Label(
          disliked ? "Remove dislike" : "Dislike",
          systemImage: disliked ? "hand.thumbsdown.fill" : "hand.thumbsdown"
        )
      }
    }
  }
}
