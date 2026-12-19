import Combine
import Foundation
import Network

final class LiveConnectivityMonitor: ObservableObject {
  enum Status: Equatable {
    case checking
    case online
    case offline
  }

  @Published private(set) var status = Status.checking
  @Published private(set) var isMetered = false
  @Published private(set) var isDataSaving = false

  private let monitor: NWPathMonitor
  private let queue = DispatchQueue(
    label: "dev.typetype.ios.connectivity"
  )

  init(monitor: NWPathMonitor = NWPathMonitor()) {
    self.monitor = monitor
    monitor.pathUpdateHandler = { [weak self] path in
      let next: Status = path.status == .satisfied
        ? .online
        : .offline
      let (isMetered, isDataSaving) = (path.isExpensive, path.isConstrained)
      DispatchQueue.main.async {
        self?.status = next
        self?.isMetered = isMetered
        self?.isDataSaving = isDataSaving
      }
    }
    monitor.start(queue: queue)
  }

  deinit {
    monitor.cancel()
  }
}
