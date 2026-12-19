import SwiftUI

struct LiveHomeServicesSection: View {
  @ObservedObject var selection: LiveServiceSelection

  var body: some View {
    let services = selection.homeCandidates
    if selection.offersHomeChoice {
      LiveSection {
        ForEach(services) { service in
          let shown = selection.homeServices.contains(service)
          Toggle(isOn: Binding(
            get: { shown },
            set: { selection.setShownOnHome($0, service) }
          )) {
            HStack(spacing: 12) {
              LiveServiceLogo(service: service)
              Text(verbatim: service.name)
            }
          }
          .disabled(shown && selection.homeServices.count == 1)
          .accessibilityIdentifier("live.settings.home-service.\(service.id)")
        }
      } header: {
        Text("Services on Home").liveSectionHeader()
      } footer: {
        Text("The services the menu at the top of Home offers on this device. At least one stays.").liveSettingsFooter()
      }
    }
  }
}
