import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// Hosted tests of the buttons of an item in the scope of the item, where
/// each one is the button of a command that the item adds there (card
/// ^y9b0k3f): the chevron of a reasoning block and a suggestion chip.
@Suite(.serialized, .hostedSerially) @MainActor struct ItemButtonCommandsHostedTests {
  /// The width of a window that shows a reasoning block or the chips.
  static let width: CGFloat = 480

  /// The size of each window of the tests.
  static let size = CGSize(width: width, height: 200)

  /// The segment of the scope above the items of a test.
  static let root = FocusSegment(kind: "itemButtonTests")

  /// The suggestions of the chip test.
  static let suggestions = ["Explain this code", "Write the tests"]

  /// The accessibility value of an open reasoning block.
  static let expandedValue = "Expanded"

  @Test func theChevronOfAReasoningInItsScopeRunsToggleReasoning() throws {
    let entry = try #require(PreviewFixtures.firstEntry(in: .previewSample, as: ThoughtEntry.self))
    let store = ExpandedBlocksStore()
    store.collapse(entry: .thought(entry))
    let system = CommandSystem()
    let thought = FocusSegment(kind: AgentScopeKind.thought, id: entry.id.rowKey)
    let harness = HostedViewHarness(size: Self.size) {
      ReasoningView(entry: entry)
        .environment(\.expandedBlocksStore, store)
        .commandScope(segment: thought)
        .commandScope(segment: Self.root)
        .commandSystem(system)
    }
    defer { harness.close() }
    harness.render()
    let path = FocusPath.root(Self.root).appending(thought)
    try #require(system.registry.definition(for: .toggleReasoning, at: path) != nil)
    let toggle = ReasoningView.toggleIdentifier(for: entry.id.rowKey)

    try harness.perform(.press, on: toggle)

    #expect(store.isExpanded(entry: .thought(entry)))
  }

  @Test func aSuggestionChipInItsScopeRunsUseSuggestion() throws {
    let model = PromptInputHostedTestModel()
    let text = Binding(get: { model.text }, set: { model.text = $0 })
    let system = CommandSystem()
    let harness = HostedViewHarness(size: Self.size) {
      SuggestionsView(suggestions: Self.suggestions)
        .environment(\.promptText, text)
        .environment(\.agentCommandSystem, system)
        .commandScope(segment: Self.root)
        .commandSystem(system)
    }
    defer { harness.close() }
    harness.render()
    let chip = SuggestionsView.chipIdentifier(at: 1)
    let path = FocusPath.root(Self.root).appending(AgentScopeKind.control(chip))
    try #require(system.registry.definition(for: .useSuggestion, at: path) != nil)

    try harness.perform(.press, on: chip)

    #expect(model.plainText == Self.suggestions[1])
  }
}
