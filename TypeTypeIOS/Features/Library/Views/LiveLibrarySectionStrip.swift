import SwiftUI

struct LiveLibraryActionGlass: ViewModifier {
  @Environment(\.themePalette) private var palette
  func body(content: Content) -> some View {
    if #available(iOS 26.0, *) {
      content.glassEffect()
    } else {
      content.background(
        palette.groupedSurface,
        in: RoundedRectangle(cornerRadius: 14, style: .continuous)
      )
    }
  }
}

struct LiveLibrarySectionStrip: View {
  @Binding var selection: LiveLibrarySection
  let sections: [LiveLibrarySection]
  let onEdit: () -> Void
  @Environment(\.themePalette) private var palette

  var body: some View {
    ScrollView(.horizontal, showsIndicators: false) {
      HStack(spacing: 8) {
        ForEach(sections) { section in
          Button {
            withAnimation(.easeInOut(duration: 0.28)) {
              selection = section
            }
          } label: {
            Text(section.title)
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(
                section == selection ? Color.primary : Color.secondary
              )
              .padding(.horizontal, 14)
              .frame(height: 36)
              .background(
                section == selection
                  ? palette.surface
                  : Color.clear,
                in: Capsule()
              )
          }
          .buttonStyle(.plain)
          .id(section)
          .accessibilityAddTraits(
            section == selection ? [.isSelected] : []
          )
        }
        Button(action: onEdit) {
          Image(systemName: "slider.horizontal.3")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.secondary)
            .frame(width: 44, height: 36)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Edit Library sections")
        .accessibilityIdentifier("live.library.edit")
      }
      .padding(.leading, 16)
      .padding(.trailing, 24)
      .scrollTargetLayout()
    }
    .liveLibrarySectionPosition(selection, in: sections, anchor: .center)
    .scrollTargetBehavior(.viewAligned)
    .mask(
      LinearGradient(
        stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.04), .init(color: .black, location: 0.9), .init(color: .clear, location: 1)],
        startPoint: .leading, endPoint: .trailing
      )
    )
    .padding(.vertical, 4)
    .background(palette.background)
  }
}
