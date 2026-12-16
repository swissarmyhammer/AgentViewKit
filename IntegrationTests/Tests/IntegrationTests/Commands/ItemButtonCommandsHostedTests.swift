import AgentViewKitTestSupport
import AppKit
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

/// The click of the pointer on the header of a reasoning block, which only a
/// real click reaches: it runs `agent.toggleReasoning` in the scope of the
/// thought row, as the button of the header and Return do. The click orders
/// the window in behind every window and off the screen, and the window stays
/// not key.
@Suite(.serialized, .hostedSerially) @MainActor struct ReasoningHeaderClickPointerHostedTests {
  /// A window with a collapsed reasoning block in the scope of its thought
  /// row, under a command system.
  @MainActor private struct HeaderBed {
    /// The reasoning of the window.
    let entry: ThoughtEntry

    /// The expanded blocks of the window.
    let store: ExpandedBlocksStore

    /// The harness that shows the window.
    let harness: HostedViewHarness<AnyView>

    init() throws {
      let entry = try #require(PreviewFixtures.firstEntry(in: .previewSample, as: ThoughtEntry.self))
      let store = ExpandedBlocksStore()
      store.collapse(entry: .thought(entry))
      let system = CommandSystem()
      let thought = FocusSegment(kind: AgentScopeKind.thought, id: entry.id.rowKey)
      self.entry = entry
      self.store = store
      harness = HostedViewHarness(size: ItemButtonCommandsHostedTests.size) {
        AnyView(
          ReasoningView(entry: entry)
            .environment(\.expandedBlocksStore, store)
            .commandScope(segment: thought)
            .commandScope(segment: ItemButtonCommandsHostedTests.root)
            .commandSystem(system))
      }
      harness.render()
    }
  }

  @Test func aClickOnTheTitleOfTheHeaderRunsToggleReasoning() async throws {
    let bed = try HeaderBed()
    defer { bed.harness.close() }

    let title = ReasoningView.titleIdentifier(for: bed.entry.id.rowKey)
    let frame = bed.harness.frame(identifier: title)
    let started = ContinuousClock.now
    try await bed.harness.sendClick(identifier: title)
    let waited = ContinuousClock.now - started

    // The click point is the center of the frame of the title. When the click
    // has no effect, the failure tells where it went: the frame, the point and
    // every element whose identifier is on the row, so a click that landed on
    // another element, or on a title that moved, shows in the log of a run on a
    // Mac that nobody can look at.
    let expanded = bed.store.isExpanded(entry: .thought(bed.entry))
    #expect(
      expanded,
      """
      The click on \(title) did not expand the block. frame \(String(describing: frame)), \
      point \(String(describing: frame.map { CGPoint(x: $0.midX, y: $0.midY) })), \
      window \(ItemButtonCommandsHostedTests.size), the click took \(waited) to deliver, \
      frontmost application \(NSWorkspace.shared.frontmostApplication?.localizedName ?? "none"), \
      key window \(NSApp.keyWindow?.title ?? "none"), elements \(bed.harness.accessibilityElements().compactMap(\.identifier))
      """)
  }

  /// A production change that fails this test: a click on the chevron button
  /// also runs the click of the header, so the block opens and closes again.
  @Test func aClickOnTheChevronOpensTheBlockOnce() async throws {
    let bed = try HeaderBed()
    defer { bed.harness.close() }

    try await bed.harness.sendClick(identifier: ReasoningView.toggleIdentifier(for: bed.entry.id.rowKey))

    #expect(bed.store.isExpanded(entry: .thought(bed.entry)))
  }
}
