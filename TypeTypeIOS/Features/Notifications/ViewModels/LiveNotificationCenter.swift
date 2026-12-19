import Foundation

@MainActor
final class LiveNotificationCenter: ObservableObject {
  @Published private(set) var unreadCount = 0 {
    didSet {
      guard let alerts else { return }
      Task { await alerts.showBadge(unreadCount) }
    }
  }
  @Published private(set) var isPolling = false

  private let service: LiveNotificationsServiceProtocol
  private let alerts: LiveNotificationAlerts?
  private var refreshTask: Task<Void, Never>?
  private var pollingTask: Task<Void, Never>?
  private var inFlightRefreshTasks: Set<Task<Void, Never>> = []
  private var pollingGeneration = 0
  private var refreshGeneration = 0

  init(service: LiveNotificationsServiceProtocol, alerts: LiveNotificationAlerts? = nil) {
    self.service = service
    self.alerts = alerts
  }

  func refresh() async {
    refreshTask?.cancel()
    refreshGeneration += 1
    let generation = refreshGeneration
    let task = Task {
      do {
        let value = try await service.unreadCount()
        guard !Task.isCancelled, refreshGeneration == generation else {
          return
        }
        unreadCount = max(value, 0)
      } catch {
      }
    }
    inFlightRefreshTasks.insert(task)
    refreshTask = task
    await task.value
    inFlightRefreshTasks.remove(task)
  }

  func refreshInBackground() async {
    guard let alerts, alerts.isAvailable else { return await refresh() }
    guard let count = await alerts.check(inForeground: false) else { return }
    synchronize(unreadCount: count)
    // iOS may suspend the app as soon as the refresh returns: the badge cannot be left to a task of its own.
    await alerts.showBadge(count)
  }

  private func alertWhatIsNew(generation: Int) async {
    guard let alerts, unreadCount > 0 || alerts.needsBaseline else { return }
    guard let count = await alerts.check(inForeground: true), pollingGeneration == generation else { return }
    synchronize(unreadCount: count)
  }

  func startPolling(interval: Duration = .seconds(60)) {
    guard pollingTask == nil else { return }
    isPolling = true
    pollingGeneration += 1
    let generation = pollingGeneration
    pollingTask = Task { [weak self] in
      guard let self else { return }
      await refresh()
      await alertWhatIsNew(generation: generation)
      while !Task.isCancelled {
        try? await Task.sleep(for: interval)
        guard !Task.isCancelled, pollingGeneration == generation else {
          break
        }
        await refresh()
        await alertWhatIsNew(generation: generation)
      }
      isPolling = false
      pollingTask = nil
    }
  }

  func stopPolling() {
    stopPollingCore()
  }

  func stopPollingAndWait() async {
    stopPollingCore()
    while let refreshTask = inFlightRefreshTasks.first {
      await refreshTask.value
      inFlightRefreshTasks.remove(refreshTask)
    }
    let pollingTask = self.pollingTask
    await pollingTask?.value
  }

  private func stopPollingCore() {
    pollingTask?.cancel()
    refreshTask?.cancel()
    refreshGeneration += 1
    pollingTask = nil
    isPolling = false
    pollingGeneration += 1
  }

  func synchronize(unreadCount: Int) {
    self.unreadCount = max(unreadCount, 0)
  }

  func clear() {
    refreshTask?.cancel()
    stopPollingCore()
    pollingGeneration += 1
    unreadCount = 0
  }
}
