import Foundation

extension LiveSubscriptionsViewModel {
  var filterLabel: String {
    switch filter {
    case .all:
      return String(localized: "All subscriptions")
    case .ungrouped:
      return String(localized: "Ungrouped")
    case .shorts:
      return String(localized: "Shorts")
    case let .group(_, name):
      return name
    }
  }

  func normalizedChannelURL(_ value: String) -> String {
    value.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
      .lowercased()
  }

  func groupIDs(for channelURL: String) -> Set<String> {
    let normalized = normalizedChannelURL(channelURL)
    guard let membership = memberships.first(
      where: { normalizedChannelURL($0.channelURL) == normalized }
    ) else {
      return []
    }
    return Set(membership.groupIDs)
  }

  func createGroup(named rawName: String) async {
    let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty, !isMutatingGroups else { return }
    await performGroupMutation {
      let group = try await self.service.createGroup(name: name)
      self.groups.append(group)
      self.groups.sort {
        $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
      }
    }
  }

  func renameGroup(_ group: LiveSubscriptionGroup, to rawName: String) async {
    let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty, !isMutatingGroups else { return }
    await performGroupMutation {
      try await self.service.renameGroup(id: group.id, name: name)
      try await self.refreshGroupData()
      if case let .group(id, _) = self.filter, id == group.id {
        self.filter = .group(id: group.id, name: name)
      }
    }
  }

  func setGroup(_ group: LiveSubscriptionGroup, hiddenFromAll: Bool) async {
    guard !isMutatingGroups, group.hiddenFromAll != nil else { return }
    await performGroupMutation {
      try await self.service.setGroup(id: group.id, hiddenFromAll: hiddenFromAll)
      if let index = self.groups.firstIndex(where: { $0.id == group.id }) {
        self.groups[index].hiddenFromAll = hiddenFromAll
      }
    }
    if groupActionError == nil, filter == .all { await reload() }
  }

  func deleteGroup(_ group: LiveSubscriptionGroup) async {
    guard !isMutatingGroups else { return }
    await performGroupMutation {
      try await self.service.deleteGroup(id: group.id)
      self.groups.removeAll { $0.id == group.id }
      self.memberships = self.memberships.map { membership in
        LiveSubscriptionGroupMembership(
          channelURL: membership.channelURL,
          name: membership.name,
          avatarURL: membership.avatarURL,
          subscribedAt: membership.subscribedAt,
          groupIDs: membership.groupIDs.filter { $0 != group.id }
        )
      }
      if case let .group(id, _) = self.filter, id == group.id {
        await self.selectFilter(.all)
      }
    }
  }

  func toggleGroupMembership(
    _ channel: LiveSubscription,
    in group: LiveSubscriptionGroup
  ) async {
    guard !isMutatingGroups else { return }
    let isMember = groupIDs(for: channel.channelURL).contains(group.id)
    await performGroupMutation {
      if isMember {
        try await self.service.removeChannel(
          channel.channelURL,
          fromGroup: group.id
        )
      } else {
        try await self.service.addChannels(
          [channel.channelURL],
          toGroup: group.id
        )
      }
      try await self.refreshMembership(of: channel.channelURL)
    }
  }

  fileprivate func refreshGroupData() async throws {
    async let groupRequest = service.groups()
    async let membershipRequest = service.memberships()
    let (loadedGroups, loadedMemberships) = try await (
      groupRequest,
      membershipRequest
    )
    groups = loadedGroups
    memberships = loadedMemberships
  }

  // Only the changed channel is read back; the group list comes along for its counts.
  fileprivate func refreshMembership(of channelURL: String) async throws {
    async let groupRequest = service.groups()
    async let lookup = service.memberships(channelURLs: [channelURL])
    let (loadedGroups, changed) = try await (groupRequest, lookup)
    groups = loadedGroups
    let normalized = normalizedChannelURL(channelURL)
    memberships.removeAll { normalizedChannelURL($0.channelURL) == normalized }
    memberships += changed
  }

  fileprivate func performGroupMutation(
    _ operation: @escaping () async throws -> Void
  ) async {
    isMutatingGroups = true
    groupActionError = nil
    defer { isMutatingGroups = false }
    do {
      try await operation()
    } catch is CancellationError {
      return
    } catch {
      groupActionError = (error as? LocalizedError)?.errorDescription
        ?? "Subscription group could not be updated."
    }
  }
}
