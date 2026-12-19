import Foundation

@MainActor
final class LiveAccountPluginsModel: ObservableObject {
  @Published private(set) var plugins: [LiveAccountPlugin] = []
  @Published private(set) var isLoaded = false
  @Published private(set) var isSaving = false
  @Published private(set) var error: String?

  private let service: LiveAccountPluginsServiceProtocol?
  private var generation = 0

  init(service: LiveAccountPluginsServiceProtocol?) {
    self.service = service
  }

  func load() async {
    guard let service else { return }
    let current = generation
    do {
      let loaded = try await service.plugins()
      guard current == generation else { return }
      plugins = loaded
      isLoaded = true
    } catch {
      AppLogger.network.failure("Reading the account plugins", error)
    }
  }

  func forget() {
    generation += 1
    plugins = []
    isLoaded = false
    error = nil
  }

  func turnOn(_ plugin: LiveAccountPlugin) async {
    await change { try await $0.save(id: plugin.id, change: LiveAccountPluginChange(acknowledged: true)) }
  }

  func turnOff(_ plugin: LiveAccountPlugin) async {
    await change { try await $0.turnOff(id: plugin.id) }
  }

  func set(_ value: LivePluginValue, for field: LiveAccountPlugin.Field, of plugin: LiveAccountPlugin) async {
    let change = field.kind == .secret
      ? LiveAccountPluginChange(secrets: [field.key: value])
      : LiveAccountPluginChange(settings: [field.key: value])
    await self.change(field: field.label) { try await $0.save(id: plugin.id, change: change) }
  }

  private func change(
    field: String? = nil, _ work: (LiveAccountPluginsServiceProtocol) async throws -> Void
  ) async {
    guard let service, !isSaving else { return }
    isSaving = true
    defer { isSaving = false }
    do {
      try await work(service)
      error = nil
    } catch {
      self.error = Self.message(for: error, field: field)
    }
    await load()
  }

  private static func message(for error: Error, field: String?) -> String {
    if case let NetworkError.statusCode(_, _, code) = error {
      if code == "plugin_field_invalid", let field { return String(localized: "The field \(field) is not valid.") }
      if code == "plugin_secrets_unavailable" { return secretsUnavailable }
    }
    return String(localized: "The plugin settings could not be saved.")
  }

  static var secretsUnavailable: String {
    String(localized: "This server cannot store secrets yet. Ask its admin to set the plugin secret key.")
  }
}
