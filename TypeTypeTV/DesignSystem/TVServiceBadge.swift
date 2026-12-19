import SwiftUI

private struct TVServicesKey: EnvironmentKey {
  static let defaultValue: LiveServiceSelection? = nil
}

extension EnvironmentValues {
  var tvServices: LiveServiceSelection? {
    get { self[TVServicesKey.self] }
    set { self[TVServicesKey.self] = newValue }
  }
}

struct TVServiceBadge: View {
  let url: String
  @Environment(\.tvServices) private var services

  var body: some View {
    if let service = services?.service(hosting: url) ?? VideoService.hosting(url) {
      HStack(spacing: 12) {
        if let icon = service.icon {
          Image(uiImage: icon).resizable().scaledToFit().frame(width: 32, height: 32)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .accessibilityHidden(true)
        }
        TVBadge(text: service.name, tone: .service)
      }
    }
  }
}

struct TVServiceLabel: View {
  let service: VideoService
  var fallback: String?

  var body: some View {
    Label {
      Text(verbatim: service.name)
    } icon: {
      if let icon = service.icon {
        Image(uiImage: icon).resizable().scaledToFit().frame(width: 36, height: 36)
          .clipShape(RoundedRectangle(cornerRadius: 6))
      } else {
        Image(systemName: fallback ?? service.systemImage)
      }
    }
  }
}
