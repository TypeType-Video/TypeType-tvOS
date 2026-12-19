import SwiftUI

struct TVRemoteAnnouncement: Equatable {
  let label: String
  let title: String
}

struct TVRemoteQueueNotice: View {
  @ObservedObject var remote: TVRemoteReceiver

  var body: some View {
    VStack {
      if let shown = remote.announcement {
        HStack(spacing: 24) {
          Image(systemName: "text.badge.checkmark").font(.system(size: 34, weight: .semibold))
          VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: shown.label).font(TVType.meta).opacity(0.8)
            Text(verbatim: shown.title).font(TVType.body).lineLimit(1)
          }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 36)
        .padding(.vertical, 22)
        .frame(maxWidth: 640)
        .fixedSize(horizontal: false, vertical: true)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: TVDimens.panelRadius))
        .accessibilityElement(children: .combine)
        .transition(.opacity)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
    .padding(.top, 330)
    .padding(.trailing, TVDimens.safeStart)
    .allowsHitTesting(false)
    .animation(.easeOut(duration: 0.2), value: remote.announcement)
  }
}
