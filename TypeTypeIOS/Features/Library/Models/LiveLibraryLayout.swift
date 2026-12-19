import Foundation

struct LiveLibraryLayoutItem: Codable, Equatable {
  let id: String
  var visible: Bool
}

struct LiveLibraryLayoutRow: Equatable, Identifiable {
  let section: LiveLibrarySection
  var isVisible = true

  var id: LiveLibrarySection { section }
}

enum LiveLibraryLayout {
  // The server refuses a longer list.
  static let maximumItems = 40

  static let defaultRows = LiveLibrarySection.allCases.map { LiveLibraryLayoutRow(section: $0) }

  static func rows(from items: [LiveLibraryLayoutItem]) -> [LiveLibraryLayoutRow] {
    var rows: [LiveLibraryLayoutRow] = []
    for item in items {
      guard let section = LiveLibrarySection(layoutID: item.id), !rows.contains(where: { $0.section == section }) else { continue }
      rows.append(LiveLibraryLayoutRow(section: section, isVisible: item.visible))
    }
    rows += defaultRows.filter { row in !rows.contains { $0.section == row.section } }
    if !rows.contains(where: \.isVisible), !rows.isEmpty {
      rows[0].isVisible = true
    }
    return rows
  }

  // Another client may store sections this app does not have: each keeps its place, or saving here would erase it there.
  static func items(
    from rows: [LiveLibraryLayoutRow],
    keeping saved: [LiveLibraryLayoutItem]
  ) -> [LiveLibraryLayoutItem] {
    var remaining = rows.map { LiveLibraryLayoutItem(id: $0.section.layoutID, visible: $0.isVisible) }[...]
    var items: [LiveLibraryLayoutItem] = []
    var foreignSlots = max(0, maximumItems - rows.count)
    for item in saved {
      if LiveLibrarySection(layoutID: item.id) != nil {
        if let next = remaining.popFirst() { items.append(next) }
      } else if foreignSlots > 0 {
        foreignSlots -= 1
        items.append(item)
      }
    }
    return items + remaining
  }
}

extension [LiveLibraryLayoutRow] {
  var visibleSections: [LiveLibrarySection] {
    filter(\.isVisible).map(\.section)
  }

  func canToggle(_ section: LiveLibrarySection) -> Bool {
    visibleSections != [section]
  }

  func toggling(_ section: LiveLibrarySection) -> Self {
    guard canToggle(section) else { return self }
    return map { row in
      row.section == section ? LiveLibraryLayoutRow(section: section, isVisible: !row.isVisible) : row
    }
  }

  func moving(_ section: LiveLibrarySection, by offset: Int) -> Self {
    guard let index = firstIndex(where: { $0.section == section }), indices.contains(index + offset) else { return self }
    var rows = self
    rows.insert(rows.remove(at: index), at: index + offset)
    return rows
  }
}
