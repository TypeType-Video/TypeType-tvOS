import SwiftUI

struct LivePageFeedbackRow: View {
  @ObservedObject var model: LivePageFeedbackModel
  @State private var explains = false
  @Environment(\.liveToasts) private var toasts

  var body: some View {
    Group {
      if model.state == .thanked {
        Label("Thank you, your opinion was saved.", systemImage: "checkmark.circle")
          .font(.subheadline)
          .foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, alignment: .center)
          .accessibilityIdentifier("live.home.page-feedback.thanks")
      } else {
        question
      }
    }
    .padding(.vertical, 12)
    .animation(.smooth(duration: 0.25), value: model.state)
    .sensoryFeedback(.success, trigger: model.state) { _, state in state == .thanked }
    .sheet(isPresented: $explains) { LivePageRefusalSheet(model: model) }
  }

  private var question: some View {
    HStack(spacing: 8) {
      Text("Does this page suit you?")
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
      if model.state == .sending {
        ProgressView().frame(minWidth: 44, minHeight: 44)
      } else {
        button("hand.thumbsup", label: "Yes, this page suits me", identifier: "live.home.page-feedback.yes") {
          Task {
            if let failure = await model.send(suits: true) { toasts?.show(failure, tone: .failure) }
          }
        }
        button("hand.thumbsdown", label: "No, this page does not suit me", identifier: "live.home.page-feedback.no") {
          explains = true
        }
      }
    }
  }

  private func button(
    _ symbol: String, label: LocalizedStringKey, identifier: String, action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      Image(systemName: symbol)
        .font(.body.weight(.medium))
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(Rectangle())
    }
    .buttonStyle(.borderless)
    .accessibilityLabel(label)
    .accessibilityIdentifier(identifier)
  }
}

private struct LivePageRefusalSheet: View {
  @ObservedObject var model: LivePageFeedbackModel
  @State private var failure: String?
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    NavigationStack {
      Form {
        LiveSection {
          Picker("What's off? (if you wish)", selection: $model.reason) {
            ForEach(LivePageRefusalReason.allCases) { reason in
              Text(verbatim: reason.title).tag(Optional(reason))
            }
          }
          .pickerStyle(.inline)
          .labelsHidden()
        } header: { Text("What's off? (if you wish)").liveSectionHeader() }
        LiveSection {
          TextField("A comment, if you wish", text: $model.comment, axis: .vertical)
            .lineLimit(3...6)
            .accessibilityIdentifier("live.home.page-feedback.comment")
        } footer: {
          if let failure { Text(verbatim: failure).foregroundStyle(.red) }
        }
      }
      .liveGroupedList()
      .navigationTitle("Your home page")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
        ToolbarItem(placement: .confirmationAction) {
          Button("Send") {
            Task {
              failure = await model.send(suits: false)
              if failure == nil { dismiss() }
            }
          }
          .disabled(model.state == .sending)
          .accessibilityIdentifier("live.home.page-feedback.send")
        }
      }
    }
    .presentationDetents([.medium, .large])
  }
}
