import EditorSwiftUI
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// The text that the kit renders from its Stencil templates: the Markdown of
/// a message and the copy text.
///
/// Each site keeps its text for the English locale of the United States
/// (characterization), and an edit of its template changes the text with no
/// change of code.
@Suite @MainActor struct TemplateTextTests {
  /// The locale of the texts of the tests.
  static let locale = Locale(identifier: "en_US")

  /// A user message and an agent message with two texts.
  static let messages = [
    ThreadExporter.MessageText(role: .user, texts: ["Read the README."]),
    ThreadExporter.MessageText(role: .assistant, texts: ["Run `swift build`.", "Done."]),
  ]

  // MARK: - The Markdown of a message

  @Test func theMarkdownOfAMessageContentPutsABlankLineBetweenTwoTexts() {
    #expect(ThreadExporter.markdown(ofTexts: ["Shown.", "Also."], templates: .bundled) == "Shown.\n\nAlso.")
  }

  @Test func anEditOfTheMessageTemplateChangesTheMessageMarkdown() throws {
    let copy = try TemplateFolderCopy(editing: .messageMarkdown, replacing: "{{ text }}", with: "> {{ text }}")
    defer { copy.remove() }

    #expect(ThreadExporter.markdown(ofTexts: ["Shown.", "Also."], templates: copy.templates) == "> Shown.\n\n> Also.")
  }

  // MARK: - The copy text

  @Test func theCopyTextHasARoleLineThenTheTextsOfEachMessage() {
    let text = AgentCommandTarget.plainText(of: Self.messages, templates: .bundled, locale: Self.locale)

    #expect(text == "User:\nRead the README.\n\nAssistant:\nRun `swift build`.\nDone.")
  }

  @Test func theCopyTextOfNoMessageIsEmpty() {
    #expect(AgentCommandTarget.plainText(of: [], templates: .bundled, locale: Self.locale).isEmpty)
  }

  @Test func anEditOfTheCopyTemplateChangesTheCopyText() throws {
    let copy = try TemplateFolderCopy(editing: .copyText, replacing: "{{ message.heading }}", with: "[{{ message.heading }}]")
    defer { copy.remove() }

    let text = AgentCommandTarget.plainText(of: Self.messages, templates: copy.templates, locale: Self.locale)

    #expect(text == "[User:]\nRead the README.\n\n[Assistant:]\nRun `swift build`.\nDone.")
  }
}
