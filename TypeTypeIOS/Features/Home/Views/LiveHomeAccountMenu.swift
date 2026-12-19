import SwiftUI

enum LiveHomeDestination: Hashable {
  case notifications
  case settings
  case account
}

// iOS 26 moves toolbar items that do not fit into a "More" button that opens nothing: on iPad and with the largest
// text sizes, notifications, settings and the account share one menu on the avatar instead.
struct LiveHomeAccountMenu: View {
  @ObservedObject var coordinator: RootCoordinator
  @ObservedObject var notificationCenter: LiveNotificationCenter
  @Binding var destination: LiveHomeDestination?
  @Environment(\.horizontalSizeClass) private var sizeClass

  var body: some View {
    Menu {
      if let user = coordinator.currentUser, !user.id.hasPrefix("guest:") {
        Button { destination = .notifications } label: {
          Label(notificationTitle, systemImage: unread > 0 ? "bell.badge" : "bell")
        }
      }
      Button {
        if sizeClass == .regular { coordinator.presentsSettings = true } else { destination = .settings }
      } label: {
        Label("Settings", systemImage: "gearshape")
      }
      Button { destination = .account } label: {
        Label("Account", systemImage: "person.crop.circle")
      }
    } label: {
      LiveToolbarAvatar(user: coordinator.currentUser, size: 30)
        .overlay(alignment: .topTrailing) {
          if unread > 0 { Circle().fill(Color.red).frame(width: 10, height: 10).offset(x: 2, y: -2) }
        }
    }
    .accessibilityLabel(Text("Account and settings"))
    .accessibilityValue(unread > 0 ? Text("\(unread) unread notifications") : Text(verbatim: ""))
    .accessibilityIdentifier("live.home.account-menu")
  }

  private var unread: Int { notificationCenter.unreadCount }

  private var notificationTitle: String {
    unread > 0 ? String(localized: "Notifications, \(unread) unread") : String(localized: "Notifications")
  }
}

struct LiveHomeDestinationView: View {
  let destination: LiveHomeDestination
  let coordinator: RootCoordinator

  var body: some View {
    switch destination {
    case .notifications: LiveNotificationsView(dependencies: coordinator.dependencies)
    case .settings: LiveSettingsView(coordinator: coordinator)
    case .account: LiveAccountView(coordinator: coordinator)
    }
  }
}
