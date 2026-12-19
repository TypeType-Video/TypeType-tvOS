import SwiftUI

struct LiveHomeView: View {
  @ObservedObject var coordinator: RootCoordinator
  @ObservedObject var notificationCenter: LiveNotificationCenter
  @StateObject var viewModel: LiveHomeViewModel
  @StateObject var refusals: LiveRecommendationRefusals
  @StateObject var pageFeedback: LivePageFeedbackModel
  @AppStorage("typetype.home.layout") var layout = LiveHomeLayout.grid
  @Environment(\.liveToasts) var toasts
  @Environment(\.horizontalSizeClass) var horizontalSizeClass
  @Environment(\.dynamicTypeSize) var dynamicTypeSize
  @State var destination: LiveHomeDestination?
  @State var selectedVideo: LiveVideoItem?
  @State var selectedChannelURL: String?

  init(coordinator: RootCoordinator) {
    self.coordinator = coordinator
    notificationCenter = coordinator.dependencies.notificationCenter
    _viewModel = StateObject(
      wrappedValue: LiveHomeViewModel(
        service: coordinator.dependencies.homeFeedService,
        historyService: coordinator.dependencies.historyService,
        settingsService: coordinator.dependencies.settingsService,
        serviceSelection: coordinator.dependencies.serviceSelection,
        imagePipeline: coordinator.dependencies.imagePipeline,
        hiddenVideos: coordinator.dependencies.hiddenVideos,
        trending: coordinator.dependencies.searchService.trending(serviceID:)
      )
    )
    _refusals = StateObject(
      wrappedValue: LiveRecommendationRefusals(service: coordinator.dependencies.recommenderFeedbackService)
    )
    _pageFeedback = StateObject(
      wrappedValue: LivePageFeedbackModel(service: coordinator.dependencies.recommenderFeedbackService)
    )
  }

  var body: some View {
    NavigationStack {
      content
        .loadsWatchProgress(viewModel.videos)
        .navigationTitle("Home")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
          brandToolbar
          titleToolbar
          accountsToolbar
        }
        .onChange(of: selectedVideo) { _, video in
          guard let video else { return }
          selectedVideo = nil
          coordinator.dependencies.playbackCoordinator.open(video)
        }
        .navigationDestination(item: $destination) { destination in
          LiveHomeDestinationView(destination: destination, coordinator: coordinator)
        }
        .navigationDestination(item: $selectedChannelURL) { channelURL in
          LiveChannelView(
            channelURL: channelURL,
            dependencies: coordinator.dependencies
          )
        }
    }
    .task {
      await viewModel.loadIfNeeded()
    }
    .accessibilityIdentifier("live.home.screen")
  }
}
