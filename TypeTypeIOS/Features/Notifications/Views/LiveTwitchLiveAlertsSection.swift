import SwiftUI

// The parent loads the model: an empty section draws nothing, so a task on it would never start.
struct LiveTwitchLiveAlertsSection: View {
  let account: LiveTwitchAccountServiceProtocol
  @ObservedObject var model: LiveTwitchLiveAlertsModel

  var body: some View {
    Group {
      if let alerts = model.alerts {
        LiveSection {
          Toggle(isOn: Binding(
            get: { alerts.enabled },
            set: { value in Task { await model.setEnabled(value, account: account) } }
          )) {
            Label("Twitch lives", systemImage: "dot.radiowaves.left.and.right")
          }
          .accessibilityIdentifier("live.notifications.twitch-live")
          if alerts.enabled {
            NavigationLink {
              LiveTwitchLiveChannelsView(account: account, model: model)
            } label: {
              Label("Twitch channels", systemImage: "person.2")
            }
          }
        } header: {
          Text("Twitch").liveSectionHeader()
        } footer: {
          Text("A notification when a channel you follow on Twitch goes live.")
        }
      }
    }
  }
}

struct LiveTwitchLiveChannelsView: View {
  let account: LiveTwitchAccountServiceProtocol
  @ObservedObject var model: LiveTwitchLiveAlertsModel
  @StateObject private var follows: LiveTwitchPagedList<LiveTwitchUser>
  @State private var search = ""

  init(account: LiveTwitchAccountServiceProtocol, model: LiveTwitchLiveAlertsModel) {
    self.account = account
    self.model = model
    _follows = StateObject(wrappedValue: LiveTwitchPagedList { try await account.followedChannels(after: $0) })
  }

  var body: some View {
    List {
      LiveSection {
        ForEach(shown) { channel in
          Toggle(isOn: Binding(
            get: { model.alerts?.notifies(channel.login) ?? false },
            set: { value in Task { await model.set(channel.login, notifies: value, account: account) } }
          )) {
            HStack(spacing: 12) {
              LiveTwitchAvatar(url: channel.avatarURL, size: 32)
              Text(verbatim: channel.name).lineLimit(1)
            }
          }
          .onAppear { if channel.id == follows.items.last?.id { Task { await follows.loadMore() } } }
        }
      } footer: {
        Text("Switch a channel off to stop its live notifications. You keep following it.")
      }
    }
    .liveGroupedList()
    .overlay {
      if follows.items.isEmpty, follows.state == .loaded {
        ContentUnavailableView("No followed channels", systemImage: "person.2.slash")
      }
    }
    .searchable(text: $search, prompt: Text("Search channels"))
    .navigationTitle("Twitch channels")
    .navigationBarTitleDisplayMode(.inline)
    .task { await follows.prepare() }
  }

  private var shown: [LiveTwitchUser] {
    let term = search.trimmingCharacters(in: .whitespaces).lowercased()
    guard !term.isEmpty else { return follows.items }
    return follows.items.filter { $0.login.lowercased().contains(term) || $0.name.lowercased().contains(term) }
  }
}

extension LiveTwitchUser: Identifiable {}
