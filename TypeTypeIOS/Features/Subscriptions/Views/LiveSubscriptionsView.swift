import SwiftUI

struct LiveSubscriptionsView: View {
  @ObservedObject var coordinator: RootCoordinator
  @StateObject var viewModel: LiveSubscriptionsViewModel
  @State var selectedVideo: LiveVideoItem?
  @State var selectedVideoChannelURL: String?
  @State var selectedChannel: LiveSubscription?
  @State var isShowingGroups = false
  @State var channelQuery = ""

  init(coordinator: RootCoordinator) {
    self.coordinator = coordinator
    _viewModel = StateObject(
      wrappedValue: LiveSubscriptionsViewModel(
        service: coordinator.dependencies.subscriptionsService,
        settingsService: coordinator.dependencies.settingsService,
        watchProgress: coordinator.dependencies.watchProgress
      )
    )
  }

  var body: some View {
    NavigationStack {
      content
        .navigationTitle("Subscriptions")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .top, spacing: 0) {
          Picker("Subscriptions", selection: $viewModel.section) {
            ForEach(LiveSubscriptionsViewModel.Section.allCases) {
              Text($0.title).tag($0)
            }
          }
          .pickerStyle(.segmented)
          .frame(maxWidth: 480)
          .frame(maxWidth: .infinity)
          .padding(.horizontal, 16)
          .padding(.vertical, 8)
          .background(.bar)
          .accessibilityIdentifier("live.subscriptions.section")
        }
        .toolbar {
          ToolbarItem(placement: .topBarTrailing) {
            LiveSubscriptionFilterMenu(viewModel: viewModel)
          }
        ToolbarItem(placement: .topBarTrailing) {
          watchedToggle
        }
        ToolbarItem(placement: .topBarTrailing) {
          Button {
            isShowingGroups = true
          } label: {
            Image(systemName: "square.stack.3d.up.fill")
          }
          .disabled(!viewModel.isUsable)
          .accessibilityLabel("Manage subscription groups")
          .accessibilityIdentifier("live.subscriptions.groups")
        }
      }
        .onChange(of: selectedVideo) { _, video in
          guard let video else { return }
          selectedVideo = nil
          coordinator.dependencies.playbackCoordinator.open(video)
        }
        .navigationDestination(
          item: $selectedVideoChannelURL
        ) { channelURL in
          LiveChannelView(
            channelURL: channelURL,
            dependencies: coordinator.dependencies
          )
        }
        .navigationDestination(item: $selectedChannel) { channel in
          LiveChannelView(
            channelURL: channel.channelURL,
            dependencies: coordinator.dependencies
          )
        }
        .navigationDestination(isPresented: $isShowingGroups) {
          LiveSubscriptionGroupsView(viewModel: viewModel)
        }
    }
    .task { await viewModel.prepare() }
    .accessibilityIdentifier("live.subscriptions.screen")
  }

  @ViewBuilder
  private var content: some View {
    switch viewModel.state {
    case .idle, .loading:
      if let wait = viewModel.feedWait {
        waiting(wait)
      } else {
        TypeTypeSkeletonList(layout: .cards)
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    case let .failed(message):
      ContentUnavailableView {
        LiveReactionLabel("Subscriptions unavailable")
      } description: {
        Text(message)
      } actions: {
        Button("Try again") {
          Task { await viewModel.reload() }
        }
      }
    case .loaded:
      loadedContent
    }
  }

  @ViewBuilder
  private var loadedContent: some View {
    switch viewModel.section {
    case .videos:
      videoFeed
    case .channels:
      channelList
    }
  }

  @ViewBuilder
  private func waiting(_ wait: LiveFeedWait) -> some View {
    switch viewModel.section {
    case .videos:
      LiveSubscriptionsWaiting(wait: wait, channels: viewModel.channels)
    case .channels:
      channelList
    }
  }

  var columns: [GridItem] {
    [
      GridItem(
        .adaptive(minimum: 330, maximum: 520),
        spacing: 22,
        alignment: .top
      ),
    ]
  }
}
