import SwiftUI

enum TVSettingsGroup: String, CaseIterable, Identifiable {
  case playback, content, blocked, performance, screensaver, remote, account, linked, instance, journal, about

  var id: String { rawValue }

  var title: LocalizedStringKey {
    switch self {
    case .playback: "Playback"
    case .content: "Content"
    case .blocked: "Blocked channels"
    case .performance: "Performance"
    case .screensaver: "Screensaver"
    case .remote: "Remote"
    case .account: "Account"
    case .linked: "Linked accounts"
    case .instance: "Instance"
    case .journal: "Journal"
    case .about: "About"
    }
  }

  var systemImage: String {
    switch self {
    case .playback: "play.rectangle"
    case .content: "square.grid.2x2"
    case .blocked: "nosign"
    case .performance: "bolt"
    case .screensaver: "moon.stars"
    case .remote: "iphone.radiowaves.left.and.right"
    case .account: "person.crop.circle"
    case .linked: "link"
    case .instance: "server.rack"
    case .journal: "doc.text.magnifyingglass"
    case .about: "info.circle"
    }
  }
}

struct TVPickerRequest: Identifiable {
  let id = UUID()
  let origin: String
  let title: LocalizedStringKey
  let summary: LocalizedStringKey?
  let choices: [TVChoice]
  let selected: String
  let apply: (String) -> Void
}

struct TVSettingsView: View {
  @ObservedObject var coordinator: RootCoordinator
  @StateObject private var model: LiveTVSettingsModel
  @State private var group = TVSettingsGroup.playback
  @State private var picker: TVPickerRequest?
  @FocusState private var railFocus: TVSettingsGroup?
  @Environment(\.tvContentFocusRequest) private var focusRequest
  @FocusState private var rowFocus: String?
  @State private var query = ""

  init(coordinator: RootCoordinator) {
    self.coordinator = coordinator
    _model = StateObject(wrappedValue: LiveTVSettingsModel(
      settingsService: coordinator.dependencies.settingsService,
      contentControls: coordinator.dependencies.contentControlsService,
      notifications: coordinator.dependencies.notificationsService
    ))
  }

  var body: some View {
    ZStack(alignment: .topLeading) {
      HStack(alignment: .top, spacing: 64) {
        VStack(alignment: .leading, spacing: 12) {
          Text("Settings").font(TVType.headline).foregroundStyle(TVPalette.textHigh).padding(.bottom, 12)
          TextField("Find a setting", text: $query)
            .frame(width: 460)
            .padding(.bottom, 16)
            .accessibilityLabel(Text("Search settings"))
          ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: 12) {
              ForEach(TVSettingsGroup.allCases) { item in
                Button { railFocus = item } label: {
                  Label(item.title, systemImage: item.systemImage)
                }
                .tvRailItem(item, selection: $group, focus: $railFocus)
              }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 24)
          }
          .padding(.horizontal, -24)
        }
        .frame(width: 460)
        .focusSection()
        ScrollView(.vertical) {
          VStack(alignment: .leading, spacing: 18) {
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
              Text(group.title).textCase(.uppercase).font(TVType.label).tracking(3.6).foregroundStyle(TVPalette.textMid)
              TVSettingsRows(group: group, model: model, coordinator: coordinator, picker: $picker, rowFocus: $rowFocus)
            } else {
              TVSettingsSearchResults(query: query) { entry in
                query = ""
                group = entry.group
                Task { rowFocus = entry.icon }
              }
            }
            if let failure = model.failure {
              Text(verbatim: failure).font(TVType.meta).foregroundStyle(TVPalette.accentSoft)
            }
          }
          .padding(.vertical, 20)
          .padding(.horizontal, 24)
        }
        .padding(.horizontal, -24)
        .scrollTargetBehavior(TVEdgeScroll(rowPitch: 137))
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .focusSection()
      }
      .padding(.leading, TVDimens.safeStart)
      .padding(.top, 40)
      .focusSection()
      .defaultFocus($railFocus, group, priority: .userInitiated)
      .onChange(of: focusRequest) { _, _ in railFocus = group }
      .disabled(picker != nil)
      if let picker {
        TVChoicePicker(title: picker.title, summary: picker.summary, choices: picker.choices, selected: picker.selected,
                       onPick: picker.apply) {
          let origin = picker.origin
          self.picker = nil
          Task { rowFocus = origin }
        }
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .tvContentEdges()
    .background(TVPalette.ink.ignoresSafeArea())
    .task { await model.load() }
    .onChange(of: railFocus) { _, focused in
      if let focused { group = focused }
    }
  }
}
