import SwiftUI

struct TVSearchView: View {
  @StateObject private var model: LiveSearchViewModel
  @StateObject private var ideas: TVSearchIdeas
  @FocusState private var entry: String?
  @Environment(\.tvRemoteSearch) private var remoteSearch
  @State private var focusResults = false
  @State private var startedOnService = false
  @EnvironmentObject private var account: TVAccountSettings
  private let services: LiveServiceSelection
  private let hidden: LiveHiddenVideos
  let onOpen: (LiveVideoItem) -> Void
  let onOpenChannel: (LiveChannelResult) -> Void
  let onOpenPlaylist: (LivePlaylistResult) -> Void

  private static let debounce: Duration = .milliseconds(180)

  init(
    dependencies: AppDependencies,
    onOpen: @escaping (LiveVideoItem) -> Void,
    onOpenChannel: @escaping (LiveChannelResult) -> Void,
    onOpenPlaylist: @escaping (LivePlaylistResult) -> Void
  ) {
    _model = StateObject(
      wrappedValue: LiveSearchViewModel(
        searchService: dependencies.searchService,
        historyService: dependencies.searchHistoryService,
        serviceSelection: dependencies.serviceSelection,
        imagePipeline: dependencies.imagePipeline,
        settingsService: dependencies.settingsService
      )
    )
    _ideas = StateObject(wrappedValue: TVSearchIdeas(service: dependencies.searchService))
    services = dependencies.serviceSelection
    hidden = dependencies.hiddenVideos
    self.onOpen = onOpen
    self.onOpenChannel = onOpenChannel
    self.onOpenPlaylist = onOpenPlaylist
  }

  var body: some View {
    ScrollView(.vertical) { screen }
      .scrollClipDisabled()
      .tvContentEdges()
      .background(TVPalette.ink.ignoresSafeArea())
      .searchable(text: $model.query, prompt: Text("Videos, channels, playlists"))
      .searchSuggestions {
        ForEach(ideas.suggestions, id: \.self) { Text(verbatim: $0).searchCompletion($0) }
      }
      .task(id: model.query) { await search() }
      .task(id: model.query) { await ideas.suggest(for: model.query, serviceID: model.selectedServiceID) }
      .task(id: model.selectedServiceID) {
        await ideas.loadTrending(serviceID: model.selectedServiceID, hidesShorts: account.settings?.hideShorts ?? false)
      }
      .onChange(of: remoteSearch, initial: true) { _, request in
        if request.id > 0, model.query != request.text { model.query = request.text }
      }
      .onChange(of: model.state) { _, state in
        guard focusResults, state == .loaded else { return }
        focusResults = false
        Task { entry = model.results.first?.id }
      }
      .task {
        await model.prepare()
        await startOnDefaultService()
      }
  }

  private func startOnDefaultService() async {
    guard !startedOnService, let service = account.settings?.defaultService else { return }
    startedOnService = true
    await services.refreshPlugins()
    if service != model.selectedServiceID, services.searchServices.contains(where: { $0.id == service }) {
      await model.selectService(service)
    }
  }

  private var screen: some View {
    VStack(alignment: .leading, spacing: 24) {
      TVSearchScope(model: model).padding(.horizontal, TVDimens.safeStart)
      panel
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .focusSection()
    }
    .frame(maxWidth: .infinity, alignment: .topLeading)
  }

  private func search() async {
    let term = model.query.trimmingCharacters(in: .whitespaces)
    guard !term.isEmpty else { return model.resetResults() }
    guard term != model.submittedQuery else { return }
    guard (try? await Task.sleep(for: Self.debounce)) != nil else { return }
    await model.submit(term, recordsHistory: false, keepsQuery: true)
  }

  @ViewBuilder
  private var panel: some View {
    switch model.state {
    case .idle:
      idle
    case .loading:
      LazyVGrid(columns: TVSearchResultList.columns, alignment: .leading, spacing: 56) {
        ForEach(0..<8, id: \.self) { _ in TVResultSkeleton() }
      }
      .padding(.top, 56)
      .padding(.horizontal, TVDimens.safeStart)
    case .empty:
      TVSearchMessage(title: "Nothing found", detail: "Try a shorter word, or search by genre or channel.")
    case let .failed(message):
      TVScreenFailure(message: message) { Task { await model.submit(model.query, recordsHistory: false, keepsQuery: true) } }
    case .loaded:
      TVSearchResultList(model: model, entry: $entry, onOpen: openResult, onOpenChannel: onOpenChannel,
                         onOpenPlaylist: onOpenPlaylist)
        .padding(.horizontal, TVDimens.safeStart)
    }
  }

  @ViewBuilder
  private var idle: some View {
    let trending = hidden.visible(ideas.trending)
    if model.history.isEmpty, trending.isEmpty {
      TVSearchMessage(title: "What do you want to watch?", detail: "Type or dictate a title, a channel or a genre.")
    } else {
      VStack(alignment: .leading, spacing: 40) {
        if !model.history.isEmpty { recentSearches }
        if !trending.isEmpty {
          TVShelfRow(shelf: LiveHomeShelf(id: "trending", title: String(localized: "Trending"), videos: trending), onOpen: onOpen)
        }
      }
      .padding(.bottom, 80)
    }
  }

  private func openResult(_ video: LiveVideoItem) {
    let term = model.submittedQuery
    Task { await model.record(term) }
    onOpen(video)
  }

  private var recentSearches: some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("RECENT SEARCHES").font(TVType.label).tracking(3.6).foregroundStyle(TVPalette.textMid)
        .padding(.leading, TVDimens.safeStart)
      ScrollView(.horizontal) {
        HStack(spacing: 20) {
          ForEach(model.history.prefix(12)) { item in
            Button {
              focusResults = true
              model.query = item.term
            } label: {
              Label(item.term, systemImage: "clock.arrow.circlepath")
            }
            .buttonStyle(.tvPill)
          }
        }
        .padding(.horizontal, TVDimens.safeStart)
        .padding(.vertical, 20)
      }
      .scrollClipDisabled()
    }
    .focusSection()
  }
}

private struct TVSearchMessage: View {
  let title: LocalizedStringKey
  let detail: LocalizedStringKey

  var body: some View {
    ContentUnavailableView(title, systemImage: "magnifyingglass", description: Text(detail))
      .padding(.top, 60)
      .frame(maxWidth: .infinity)
  }
}
