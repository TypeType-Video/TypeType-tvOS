import SwiftUI
import Translation

// Translated by the system on the device: the comment goes neither to the instance nor to a translation website.
struct LiveCommentTranslationModifier: ViewModifier {
  @ObservedObject var translations: LiveCommentTranslations

  static var isSupported: Bool {
    if #available(iOS 17.4, *) { return true }
    return false
  }

  func body(content: Content) -> some View {
    if #available(iOS 18.0, *) {
      content.modifier(LiveCommentTranslationInPlace(translations: translations))
    } else if #available(iOS 17.4, *) {
      content.modifier(LiveCommentTranslationSheet(translations: translations))
    } else {
      content
    }
  }
}

@available(iOS 18.0, *)
private struct LiveCommentTranslationInPlace: ViewModifier {
  @ObservedObject var translations: LiveCommentTranslations
  @State private var configuration: TranslationSession.Configuration?

  func body(content: Content) -> some View {
    content
      .onChange(of: translations.requests) {
        if configuration == nil {
          configuration = .init(target: Locale.Language(identifier: LiveCommentTranslations.deviceLanguage))
        } else {
          configuration?.invalidate()
        }
      }
      .translationTask(configuration) { session in
        await translations.drain { try await session.translate($0).targetText }
      }
  }
}

@available(iOS 17.4, *)
private struct LiveCommentTranslationSheet: ViewModifier {
  @ObservedObject var translations: LiveCommentTranslations
  @State private var text = ""
  @State private var isPresented = false

  func body(content: Content) -> some View {
    content
      .onChange(of: translations.requests) {
        guard let next = translations.handOver() else { return }
        text = next
        isPresented = true
      }
      .translationPresentation(isPresented: $isPresented, text: text)
  }
}
