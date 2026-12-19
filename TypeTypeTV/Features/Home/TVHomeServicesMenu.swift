import SwiftUI

struct TVHomeServicesMenu: View {
  @ObservedObject var selection: LiveServiceSelection

  var body: some View {
    if selection.offersHomeChoice {
      let shown = selection.homeServices
      Menu {
        ForEach(selection.homeCandidates) { service in
          Toggle(isOn: Binding(
            get: { shown.contains(service) },
            set: { selection.setShownOnHome($0, service) }
          )) {
            TVServiceLabel(service: service)
          }
          .disabled(shown == [service])
        }
      } label: {
        Label("Services", systemImage: "square.grid.2x2")
      }
      .menuActionDismissBehavior(.disabled)
      .buttonStyle(.tvPill)
      .accessibilityLabel(Text("Services"))
      .accessibilityHint(Text("Chooses the services Home shows on this TV."))
      .accessibilityIdentifier("tv.home.services")
    }
  }
}
