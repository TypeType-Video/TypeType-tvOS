import Combine
import Foundation
import UIKit

@MainActor
final class LiveServiceSelection: ObservableObject {
  @Published private(set) var selectedID: Int
  @Published private(set) var services: [VideoService]
  @Published private(set) var hiddenHomeIDs: Set<Int> = []
  @Published private(set) var errorMessage: String?

  private enum Storage {
    static let selectedID = "live.selected-video-service"
  }

  private static let pluginLifetime: TimeInterval = 300

  private let settingsService: LiveSettingsServiceProtocol
  private let catalog: LiveServerServicesServiceProtocol?
  private let loadIcon: (URL) async -> UIImage?
  private let homeChoice: LiveHomeServiceChoice
  private let defaults: UserDefaults
  private var serverID = ""
  private var generation = 0
  private var pluginsLoadedAt: Date?
  private var pluginTask: Task<Void, Never>?
  private var refreshTask: Task<Void, Never>?

  init(
    settingsService: LiveSettingsServiceProtocol,
    defaults: UserDefaults = .standard,
    catalog: LiveServerServicesServiceProtocol? = nil,
    loadIcon: @escaping (URL) async -> UIImage? = { _ in nil }
  ) {
    self.settingsService = settingsService
    self.defaults = defaults
    self.catalog = catalog
    self.loadIcon = loadIcon
    homeChoice = LiveHomeServiceChoice(defaults: defaults)
    let cachedID = defaults.object(forKey: Storage.selectedID) as? Int ?? 0
    selectedID = cachedID
    services = [VideoService.service(for: 0)]
  }

  func configure(supportedServiceIDs: [Int], serverID: String = "") {
    let resolved = VideoService.supported(supportedServiceIDs)
    let plugins = serverID == self.serverID ? services.filter(\.isPlugin) : []
    if serverID != self.serverID {
      generation += 1
      pluginsLoadedAt = nil
      pluginTask?.cancel()
      pluginTask = nil
    }
    self.serverID = serverID
    hiddenHomeIDs = homeChoice.hiddenIDs(serverID: serverID)
    services = (resolved.isEmpty ? [VideoService.service(for: 0)] : resolved) + plugins
    apply(selectedID)
  }

  func refresh() async {
    refreshTask?.cancel()
    let task = Task { [settingsService] in
      async let plugins: Void = refreshPlugins()
      do {
        let settings = try await settingsService.settings()
        guard !Task.isCancelled else { return }
        apply(settings.defaultService)
        errorMessage = nil
      } catch is CancellationError {
        return
      } catch {
        errorMessage = Self.message(for: error)
      }
      await plugins
    }
    refreshTask = task
    await task.value
  }

  // A failed read keeps the plugins already known and the saved choice; only an answer can take them away.
  func refreshPlugins() async {
    if let pluginsLoadedAt, Date().timeIntervalSince(pluginsLoadedAt) < Self.pluginLifetime { return }
    if let pluginTask { return await pluginTask.value }
    guard let catalog else { return }
    let current = generation
    let task = Task {
      defer { if current == generation { pluginTask = nil } }
      guard let offered = try? await catalog.services(), current == generation, !Task.isCancelled else { return }
      pluginsLoadedAt = Date()
      let known = Dictionary(services.map { ($0.iconPath, $0.icon) }, uniquingKeysWith: { first, _ in first })
      var plugins = offered.filter(\.isUsablePlugin).map(VideoService.init(plugin:)).sorted { $0.id < $1.id }
      for index in plugins.indices {
        plugins[index].icon = known[plugins[index].iconPath] ?? nil
      }
      let updated = services.filter { !$0.isPlugin } + plugins
      if services != updated { services = updated }
      apply(selectedID)
      await loadIcons(generation: current)
    }
    pluginTask = task
    await task.value
  }

  // A cold start on a plugin waits for the list: until then nobody knows whether the instance still has it.
  var selectedPluginIsPending: Bool {
    catalog != nil && selectedID >= LiveServerService.firstPluginID && pluginsLoadedAt == nil
  }

  func saveHiddenHomeIDs(_ hidden: Set<Int>) {
    homeChoice.save(hidden, serverID: serverID)
    hiddenHomeIDs = hidden
  }

  // Applied before the save so the feed switches at once; a refused save puts the previous service back.
  func select(_ serviceID: Int) async {
    guard services.contains(where: { $0.id == serviceID }) else { return }
    guard selectedID != serviceID else { return }
    let previousID = selectedID
    apply(serviceID)
    do {
      var settings = try await settingsService.settings()
      settings.defaultService = serviceID
      let updated = try await settingsService.update(settings)
      guard selectedID == serviceID else { return }
      apply(updated.defaultService)
      errorMessage = nil
    } catch {
      guard selectedID == serviceID else { return }
      apply(previousID)
      errorMessage = Self.message(for: error)
    }
  }

  func synchronize(with settings: LiveSettings) {
    apply(settings.defaultService)
  }

  func dismissError() {
    errorMessage = nil
  }

  private func loadIcons(generation: Int) async {
    for service in services where service.isPlugin && service.icon == nil {
      guard let url = LiveImageURLResolver.resolve(service.iconPath), let image = await loadIcon(url) else { continue }
      guard generation == self.generation, let index = services.firstIndex(where: { $0.id == service.id }) else { return }
      services[index].icon = image.sizedForMenus()
    }
  }

  private func apply(_ candidateID: Int) {
    let waits = catalog != nil && candidateID >= LiveServerService.firstPluginID && pluginsLoadedAt == nil
    let resolvedID = waits || services.contains { $0.id == candidateID } ? candidateID : services.first?.id ?? 0
    if selectedID != resolvedID { selectedID = resolvedID }
    defaults.set(resolvedID, forKey: Storage.selectedID)
  }

  private static func message(for error: Error) -> String {
    (error as? LocalizedError)?.errorDescription
      ?? "The default service could not be updated."
  }
}
