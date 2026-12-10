import EditorStyle
import EditorSwiftUI
import SwiftUI

/// A horizontal row of suggested prompts in Liquid Glass chips (plan.md §9 D).
///
/// A tap on a chip sets the composer text to the suggestion. The view writes
/// the text through ``SwiftUI/EnvironmentValues/promptText``, the
/// ``PromptEditorContext/text`` binding of the nearest ``PromptInputView``.
/// The view is empty when the list is empty, or when it is not in a composer.
///
/// ``DefaultPromptAccessory`` shows this view with the prompts of
/// ``SwiftUI/EnvironmentValues/promptSuggestions``, in the empty state and
/// while the agent does not run.
///
/// The glass of each chip has the id ``FloatingGlassID/suggestion(_:)`` with
/// the position of the chip (`.floatingGlassID(_:)`). Thus the
/// chips morph when they show or hide next to the composer (D113 answer 2).
public struct SuggestionsView: View {
  /// The start of the accessibility identifier of each chip.
  public static let chipIdentifierPrefix = "prompt-suggestion-"

  /// The symbol of each chip.
  static let chipSymbol = AgentSymbol.suggestion

  /// The suggested prompts, in the order to show.
  let suggestions: [String]

  @Environment(\.promptText) private var text
  @Environment(\.editorStyle) private var editorStyle

  /// Makes the row.
  ///
  /// - Parameter suggestions: The suggested prompts, in the order to show.
  public init(suggestions: [String]) {
    self.suggestions = suggestions
  }

  /// The accessibility identifier of the chip at `index`.
  ///
  /// Two suggestions can have the same text, so the identifier holds the
  /// position of the chip.
  ///
  /// - Parameter index: The position of the suggestion in the list.
  /// - Returns: The identifier, such as `prompt-suggestion-0`.
  public static func chipIdentifier(at index: Int) -> String {
    AccessibilityIdentifier.make(prefix: chipIdentifierPrefix, value: String(index))
  }

  public var body: some View {
    if let text, !suggestions.isEmpty {
      EditorScrollView(.horizontal) {
        HStack(spacing: editorStyle.spacing.s) {
          ForEach(Array(suggestions.enumerated()), id: \.offset) { index, suggestion in
            SuggestionChip(suggestion: suggestion, index: index, text: text)
          }
        }
      }
      .scrollIndicators(.hidden)
    }
  }
}

/// One chip of a ``SuggestionsView``: an EditorKit `EditorButton` in the
/// action look, a Liquid Glass button that sets the composer text to its
/// suggestion. With too little room it shows its symbol alone, and its
/// suggestion stays its label and its tooltip.
///
/// In the scope of the chip (`agentControl:prompt-suggestion-<index>`), the
/// chip adds Use Suggestion (`agent.useSuggestion`) there and is the button
/// of that command, with the suggestion as its caption, so a press, Space
/// and the palette run the same command (card ^y9b0k3f). Out of an agent
/// command scope, the chip has no scope, and a press sets the text.
struct SuggestionChip: View {
  /// The suggested prompt of the chip.
  let suggestion: String

  /// The position of the chip in the list of suggestions.
  let index: Int

  /// The composer text that a tap on the chip sets.
  let text: Binding<AttributedString>

  var body: some View {
    let identifier = SuggestionsView.chipIdentifier(at: index)
    OwnScopeCommandView(segment: AgentScopeKind.control(identifier)) {
      [.useSuggestion(suggestion) { use($0) }]
    } bound: {
      EditorButton(command: .useSuggestion, look: .action)
    } unbound: {
      EditorButton(suggestion, systemImage: SuggestionsView.chipSymbol, look: .action) { use(suggestion) }
    }
    .floatingGlassAction(glassID: FloatingGlassID.suggestion(index), identifier: identifier)
  }

  /// Sets the composer text to `suggestion`.
  ///
  /// - Parameter suggestion: The suggested prompt.
  private func use(_ suggestion: String) {
    text.wrappedValue = AttributedString(suggestion)
  }
}

#Preview("Suggestions") {
  @Previewable @State var text = AttributedString()
  SuggestionsView(suggestions: PreviewFixtures.suggestions)
    .environment(\.promptText, $text)
}
