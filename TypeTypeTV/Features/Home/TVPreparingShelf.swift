import SwiftUI

struct TVPreparingShelf: View {
  let title: String

  var body: some View {
    VStack(alignment: .leading, spacing: 24) {
      Text(verbatim: title.uppercased())
        .font(TVType.label).tracking(3.6).foregroundStyle(TVPalette.textMid)
      HStack(spacing: 40) {
        ForEach(0..<5, id: \.self) { _ in
          RoundedRectangle(cornerRadius: TVDimens.cardRadius).fill(TVPalette.surfaceRaised)
            .frame(width: 392, height: 220)
        }
      }
      .padding(.vertical, 24)
      Text("Your home page is being prepared. It will show up by itself.")
        .font(TVType.meta).foregroundStyle(TVPalette.textMid)
    }
    .padding(.leading, TVDimens.safeStart)
    .frame(width: 1920, alignment: .leading)
    .clipped()
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text("Your home page is being prepared. It will show up by itself."))
  }
}
