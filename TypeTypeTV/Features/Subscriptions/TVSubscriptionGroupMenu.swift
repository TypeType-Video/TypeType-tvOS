import SwiftUI

struct TVSubscriptionGroupMenu: View {
  @ObservedObject var model: LiveSubscriptionsViewModel

  private var filters: [LiveSubscriptionFilter] {
    [.all, .ungrouped] + model.groups.map { .group(id: $0.id, name: $0.name) }
  }

  var body: some View {
    if !model.groups.isEmpty {
      Menu {
        ForEach(filters, id: \.self) { filter in
          Toggle(isOn: Binding(get: { model.filter == filter }, set: { _ in Task { await model.selectFilter(filter) } })) {
            title(filter)
          }
        }
      } label: {
        Label { title(model.filter) } icon: { Image(systemName: "square.stack.3d.up") }
      }
      .buttonStyle(.tvPill)
      .accessibilityLabel(Text("Subscription filter"))
      .accessibilityValue(title(model.filter))
      .accessibilityIdentifier("tv.subscriptions.group")
    }
  }

  private func title(_ filter: LiveSubscriptionFilter) -> Text {
    switch filter {
    case .all: Text("All subscriptions")
    case .ungrouped: Text("Ungrouped")
    case .shorts: Text("Shorts")
    case let .group(_, name): Text(verbatim: name)
    }
  }
}
