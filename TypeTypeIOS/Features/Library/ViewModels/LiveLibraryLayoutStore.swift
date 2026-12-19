import SwiftUI

// One store per account. The order applies at once and survives offline; the server copy follows.
@MainActor
final class LiveLibraryLayoutStore: ObservableObject {
  private struct Saved: Codable {
    var items: [LiveLibraryLayoutItem] = []
    var needsUpload = false
  }

  @Published private(set) var rows: [LiveLibraryLayoutRow]

  var visibleSections: [LiveLibrarySection] { rows.visibleSections }
  var isDefault: Bool { rows == LiveLibraryLayout.defaultRows }

  private let service: LiveLibraryLayoutServiceProtocol?
  private let scope: String?
  private let currentScope: () -> String?
  private let defaults: UserDefaults
  private let uploadDelay: Duration
  private var saved: Saved
  private var revision = 0
  private var upload: Task<Void, Never>?

  init(
    service: LiveLibraryLayoutServiceProtocol?,
    currentScope: @escaping () -> String?,
    defaults: UserDefaults = .standard,
    uploadDelay: Duration = .milliseconds(600)
  ) {
    self.service = service
    self.currentScope = currentScope
    self.defaults = defaults
    self.uploadDelay = uploadDelay
    scope = currentScope()
    let saved = Self.load(scope: scope, from: defaults)
    self.saved = saved
    rows = LiveLibraryLayout.rows(from: saved.items)
  }

  func opening(_ section: LiveLibrarySection) -> LiveLibrarySection {
    visibleSections.contains(section) ? section : visibleSections.first ?? section
  }

  func toggle(_ section: LiveLibrarySection) {
    apply(rows.toggling(section))
  }

  func move(_ section: LiveLibrarySection, by offset: Int) {
    apply(rows.moving(section, by: offset))
  }

  func move(fromOffsets source: IndexSet, toOffset destination: Int) {
    var moved = rows
    moved.move(fromOffsets: source, toOffset: destination)
    apply(moved)
  }

  func reset() {
    apply(LiveLibraryLayout.defaultRows)
  }

  func refresh() async {
    if saved.needsUpload {
      await sendToServer()
      return
    }
    let started = revision
    do {
      guard let service, isCurrent, let items = try await service.items() else { return }
      guard started == revision, isCurrent else { return }
      store(Saved(items: items))
      let latest = LiveLibraryLayout.rows(from: items)
      if latest != rows { rows = latest }
    } catch {
      report("Loading the Library layout", error)
    }
  }

  private var isCurrent: Bool { scope != nil && currentScope() == scope }

  private func apply(_ newRows: [LiveLibraryLayoutRow]) {
    guard newRows != rows else { return }
    rows = newRows
    revision += 1
    store(Saved(items: LiveLibraryLayout.items(from: newRows, keeping: saved.items), needsUpload: true))
    upload?.cancel()
    upload = Task { [weak self, uploadDelay] in
      do {
        try await Task.sleep(for: uploadDelay)
      } catch {
        return
      }
      await self?.sendToServer()
    }
  }

  private func sendToServer() async {
    let started = revision
    do {
      guard let service, isCurrent, let latest = try await service.items() else { return }
      // The request carries the token of whoever is signed in now: never send one account's order to another.
      guard started == revision, isCurrent else { return }
      let items = LiveLibraryLayout.items(from: rows, keeping: latest)
      try await service.save(items)
      guard started == revision else { return }
      store(Saved(items: items))
    } catch {
      report("Saving the Library layout", error)
    }
  }

  private func report(_ action: String, _ error: Error) {
    guard !Task.isCancelled else { return }
    AppLogger.app.failure(action, error)
  }

  private func store(_ value: Saved) {
    saved = value
    guard let scope else { return }
    do {
      defaults.set(try JSONEncoder().encode(value), forKey: Self.key(scope))
    } catch {
      AppLogger.app.failure("Keeping the Library layout", error)
    }
  }

  private static func load(scope: String?, from defaults: UserDefaults) -> Saved {
    guard let scope, let data = defaults.data(forKey: key(scope)) else { return Saved() }
    do {
      return try JSONDecoder().decode(Saved.self, from: data)
    } catch {
      AppLogger.app.failure("Reading the Library layout", error)
      return Saved()
    }
  }

  private static func key(_ scope: String) -> String { "live.library.layout.\(scope)" }
}
