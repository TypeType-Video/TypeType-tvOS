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
      } else if fallback == nil, let logo = service.menuLogo {
        Image(uiImage: logo)
      } else {
        Image(systemName: fallback ?? service.systemImage)
      }
    }
  }
}

private extension VideoService {
  var menuLogo: UIImage? {
    guard let assetName, let image = UIImage(named: assetName) else { return nil }
    let size = CGSize(width: 40, height: 40)
    return UIGraphicsImageRenderer(size: size)
      .image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
      .withRenderingMode(.alwaysTemplate)
  }
}
