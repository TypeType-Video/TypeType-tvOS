import Combine
import Foundation
import UIKit

extension LiveServiceSelection {
  // Sent before the new values land: read the selection on the next turn of the main actor.
  var changes: AnyPublisher<Void, Never> {
    Publishers.CombineLatest3($selectedID, $services, $hiddenHomeIDs)
      .dropFirst()
      .map { _ in () }
      .eraseToAnyPublisher()
  }

  var searchServices: [VideoService] {
    services.filter(\.searches)
  }

  var homeCandidates: [VideoService] {
    services.filter(\.fillsHome)
  }

  var homeServices: [VideoService] {
    let shown = homeCandidates.filter { !hiddenHomeIDs.contains($0.id) }
    return shown.isEmpty ? homeCandidates : shown
  }

  // A choice made while a plugin was there must stay reachable once it is gone.
  var offersHomeChoice: Bool {
    services.contains(where: \.isPlugin) || !hiddenHomeIDs.isEmpty
  }

  var homeServiceID: Int {
    Self.offered(selectedID, in: homeServices, pending: selectedPluginIsPending)
  }

  var searchServiceID: Int {
    Self.offered(selectedID, in: searchServices, pending: selectedPluginIsPending)
  }

  func service(hosting url: String) -> VideoService? {
    if let builtIn = VideoService.hosting(url) { return builtIn }
    guard let url = URL(string: url) else { return nil }
    return services.first { $0.hosts(url) }
  }

  var pluginHosts: [String] {
    services.flatMap(\.urlHosts)
  }

  // One service always stays: a home with none would have nothing to load.
  @discardableResult
  func setShownOnHome(_ shown: Bool, _ service: VideoService) -> Bool {
    var hidden = hiddenHomeIDs
    if shown { hidden.remove(service.id) } else { hidden.insert(service.id) }
    guard homeCandidates.contains(where: { !hidden.contains($0.id) }) else { return false }
    saveHiddenHomeIDs(hidden)
    return true
  }

  private static func offered(_ id: Int, in services: [VideoService], pending: Bool) -> Int {
    if pending || services.contains(where: { $0.id == id }) { return id }
    return services.first?.id ?? 0
  }
}

extension UIImage {
  // Menus draw an image at its own size: the pixels stay, only the point size shrinks to a menu icon.
  func sizedForMenus(_ side: CGFloat = 24) -> UIImage {
    guard let cgImage else { return self }
    return UIImage(cgImage: cgImage, scale: CGFloat(cgImage.width) / side, orientation: imageOrientation)
      .withRenderingMode(.alwaysOriginal)
  }
}
