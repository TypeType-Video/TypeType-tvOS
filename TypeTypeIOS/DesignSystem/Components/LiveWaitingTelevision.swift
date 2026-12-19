import SwiftUI

// The TypeType logo as a working television: it zaps through the channels, or looks for a signal when there is none.
struct LiveWaitingTelevision<Picture: View>: View {
  let channels: [LiveSubscription]
  let noSignal: Bool
  let size: CGFloat
  @ViewBuilder let picture: (LiveSubscription) -> Picture
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var turn = 0

  private var unit: CGFloat { size / 256 }
  private var tilt: Double { noSignal ? Double(turn * 47 % 37 - 18) : Double(turn * 37 % 9 - 4) }
  private var moves: Bool { !reduceMotion && (noSignal || channels.count > 1) }

  var body: some View {
    ZStack(alignment: .topLeading) {
      screen
      TelevisionAntenna()
        .stroke(.tint, style: StrokeStyle(lineWidth: unit * 13, lineCap: .round))
        .rotationEffect(.degrees(turn == 0 ? 0 : tilt), anchor: UnitPoint(x: 0.5, y: 72 / 256))
      TelevisionCabinet().stroke(.tint, lineWidth: unit * 13)
      knob(y: 116, degrees: Double(turn) * 45)
      knob(y: 164, degrees: Double(turn) * -15)
    }
    .frame(width: size, height: size)
    .animation(reduceMotion ? nil : .spring(response: 0.5, dampingFraction: 0.45), value: turn)
    .task(id: moves) {
      while moves {
        guard (try? await Task.sleep(for: .milliseconds(1_100))) != nil else { return }
        turn += 1
      }
    }
    .accessibilityHidden(true)
  }

  private var screen: some View {
    ZStack(alignment: .topTrailing) {
      Color.black
      if !noSignal, !channels.isEmpty {
        let position = turn % channels.count
        // The next picture loads under the one on screen.
        channel(channels[(position + 1) % channels.count])
        channel(channels[position])
        Text(verbatim: String(format: "%02d", position + 1))
          .font(.system(size: unit * 20, weight: .bold, design: .monospaced))
          .foregroundStyle(.green)
          .shadow(color: .black, radius: unit * 3)
          .padding(.horizontal, unit * 8)
          .padding(.vertical, unit * 5)
      }
      LiveTelevisionSnow(turn: turn, lasts: noSignal, isStill: !moves)
    }
    .frame(width: unit * 111, height: unit * 127)
    .clipped()
    .offset(x: unit * 37, y: unit * 77)
    .transaction { $0.animation = nil }
  }

  private func channel(_ channel: LiveSubscription) -> some View {
    ZStack {
      Rectangle().fill(.tint)
      Text(verbatim: String(channel.name.prefix(1)).uppercased())
        .font(.system(size: unit * 48, weight: .bold))
        .foregroundStyle(.white)
      if !channel.avatarURL.isEmpty { picture(channel) }
    }
    .frame(width: unit * 111, height: unit * 127)
    .clipped()
    .id(channel.id)
  }

  private func knob(y: CGFloat, degrees: Double) -> some View {
    Circle()
      .fill(.tint)
      .overlay(alignment: .top) {
        Capsule().fill(.background).frame(width: unit * 5, height: unit * 11).padding(.top, unit * 2)
      }
      .frame(width: unit * 28, height: unit * 28)
      .rotationEffect(.degrees(noSignal ? 0 : degrees))
      .offset(x: unit * 174, y: unit * (y - 14))
  }
}

private struct TelevisionAntenna: Shape {
  func path(in rect: CGRect) -> Path {
    let unit = rect.width / 256
    return Path { path in
      path.move(to: CGPoint(x: 80 * unit, y: 24 * unit))
      path.addLine(to: CGPoint(x: 128 * unit, y: 72 * unit))
      path.addLine(to: CGPoint(x: 176 * unit, y: 24 * unit))
    }
  }
}

private struct TelevisionCabinet: Shape {
  func path(in rect: CGRect) -> Path {
    let unit = rect.width / 256
    return Path { path in
      path.addRoundedRect(
        in: CGRect(x: 32 * unit, y: 72 * unit, width: 192 * unit, height: 136 * unit),
        cornerSize: CGSize(width: 8 * unit, height: 8 * unit)
      )
      path.move(to: CGPoint(x: 152 * unit, y: 72 * unit))
      path.addLine(to: CGPoint(x: 152 * unit, y: 208 * unit))
    }
  }
}
