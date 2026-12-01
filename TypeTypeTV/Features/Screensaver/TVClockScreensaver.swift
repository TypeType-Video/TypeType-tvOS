import SwiftUI

enum TVScreensaver {
  static let key = "tv.screensaver.clock"
  static let idleLimit: Duration = .seconds(300)
}

struct TVClockScreensaver: ViewModifier {
  let allowed: Bool
  @Binding var showing: Bool
  @AppStorage(TVScreensaver.key) private var enabled = true
  @StateObject private var idle = TVIdleWatch()

  func body(content: Content) -> some View {
    content
      .fullScreenCover(isPresented: $showing) { TVClockScreen { showing = false } }
      .task(id: allowed && enabled) {
        idle.install()
        idle.touch()
        guard allowed, enabled else { return }
        while (try? await Task.sleep(for: .seconds(10))) != nil {
          if !showing, idle.idleTime >= TVScreensaver.idleLimit {
            TVJournal.note("screensaver", "clock shown")
            showing = true
          }
        }
      }
      .onChange(of: showing) { _, shown in if !shown { idle.touch() } }
  }
}

private struct TVClockScreen: View {
  let onWake: () -> Void
  @State private var offset = CGSize.zero

  var body: some View {
    TimelineView(.periodic(from: .now, by: 1)) { context in
      VStack(spacing: 16) {
        Text(context.date, format: .dateTime.hour().minute())
          .font(.system(size: 220, weight: .thin, design: .rounded))
          .monospacedDigit()
          .foregroundStyle(TVPalette.textHigh)
        Text(context.date, format: .dateTime.weekday(.wide).day().month(.wide))
          .font(TVType.headline)
          .foregroundStyle(TVPalette.textMid)
      }
      .offset(offset)
      .accessibilityElement(children: .combine)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color.black.ignoresSafeArea())
    .focusable()
    .onTapGesture(perform: onWake)
    .onExitCommand(perform: onWake)
    .onMoveCommand { _ in onWake() }
    .onPlayPauseCommand(perform: onWake)
    .accessibilityHint(Text("Press any button to come back."))
    .accessibilityIdentifier("tv.screensaver")
    .task {
      while (try? await Task.sleep(for: .seconds(60))) != nil {
        withAnimation(.easeInOut(duration: 2)) {
          offset = CGSize(width: .random(in: -320...320), height: .random(in: -180...180))
        }
      }
    }
  }
}
