import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsTestSupport
import EditorCommandsUI
import EditorTestSupport
import Foundation
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// Tests for Scroll to Top (``AgentCommandVerb/scrollToTop``, card ^gvwfnbd).
///
/// The verb scrolls the transcript to the first loaded item. It does not
/// load the earlier items that Load Earlier did not load. It does not move
/// the focus, as Scroll to Bottom. It has no key: Home stays the first item,
/// and Command-Up Arrow stays Enclosing. The tests use the fixture of
/// ``PromptJumpTests``: the thread scope with the transcript scope and the
/// item scope of each row, scroll anchors that record each scroll target,
/// the last row in view, and the recorder of the focus moves. No test shows
/// a window.
@MainActor struct ScrollToTopCommandTests {
  /// The verb of the tests.
  static let verb = AgentCommandVerb.scrollToTop

  /// Tells if the verb is available in `fixture`.
  ///
  /// - Parameter fixture: The fixture.
  /// - Returns: `true` when the verb is available.
  static func isAvailable(in fixture: PromptJumpTests.Fixture) throws -> Bool {
    try AgentCommandsTests.isAvailable(verb, in: fixture.base)
  }

  // MARK: - Menu and palette

  /// A production change that fails this test: the verb has another id or
  /// title, so the palette and the keybindings editor do not show it.
  @Test func theVerbIsScrollToTop() {
    #expect(Self.verb.id == "agent.scrollToTop")
    #expect(Self.verb.title == "Scroll to Top")
    #expect(Self.verb.group == .navigate)
  }

  /// A production change that fails this test: Scroll to Top is not in the
  /// View menu next to Scroll to Bottom.
  @Test func theVerbIsInTheViewMenuNextToScrollToBottom() throws {
    let top = try #require(Self.verb.menu)
    let bottom = try #require(AgentCommandVerb.scrollToBottom.menu)

    #expect(top.path == .view)
    #expect(top.group == bottom.group)
    #expect(top.order < bottom.order)
  }

  /// A production change that fails this test: the palette of a focused
  /// thread does not list the verb, or its row shows a key. Home stays the
  /// first item, and Command-Up Arrow stays Enclosing (decision of the user,
  /// 2026-12-08).
  @Test func thePaletteRowHasNoKey() throws {
    let fixture = PromptJumpTests.makeFixture()
    let path = fixture.base.path

    let definition = try #require(fixture.base.system.registry.definition(for: Self.verb.id, at: path))

    #expect(fixture.base.system.registry.eligible(path: path).contains { $0.id == Self.verb.id })
    #expect(definition.keys.isEmpty)
    #expect(AgentKeymap.defaultKeys[Self.verb] == nil)
  }

  // MARK: - Availability

  /// A production change that fails this test: the verb is not available
  /// while the last row is in view.
  @Test func theVerbIsAvailableAwayFromTheTop() throws {
    let fixture = PromptJumpTests.makeFixture()

    #expect(try Self.isAvailable(in: fixture))
  }

  /// A production change that fails this test: the verb has a rule for the
  /// top of the list. Such a rule reads the rows in view with no tracking,
  /// so the View menu keeps a stale state, and it is wrong for a first row
  /// that is taller than the list. The verb stays available at the top and
  /// after a scroll down from the top.
  @Test func theVerbStaysAvailableAtTheTopAndAfterAScrollDown() throws {
    let fixture = PromptJumpTests.makeFixture()
    let anchors = try #require(fixture.target.anchors)
    let keys = fixture.session.transcript.map(\.rowKey)
    anchors.noteFirstLoadedItem(keys[0])
    anchors.noteVisible(ids: [keys[0], keys[1]], distanceFromBottom: .greatestFiniteMagnitude)
    anchors.noteTopEdge(true)
    try #require(try Self.isAvailable(in: fixture))

    anchors.noteTopEdge(false)
    anchors.noteVisible(ids: [keys[3], keys[4]], distanceFromBottom: .greatestFiniteMagnitude)

    #expect(try Self.isAvailable(in: fixture))
  }

  /// A production change that fails this test: when the host hides each
  /// entry, the verb falls back to the first entry of the transcript. That
  /// entry has no row, so the jump moves nothing, and its anchor stops the
  /// list from following the bottom.
  @Test func aListThatShowsNoItemMakesTheVerbUnavailable() throws {
    let fixture = PromptJumpTests.makeFixture()
    let anchors = try #require(fixture.target.anchors)
    anchors.noteFirstLoadedItem(nil)

    #expect(UnavailableReasonTests.reason(of: Self.verb, in: fixture.base) == "The thread has no shown items.")
    #expect(!fixture.base.system.perform(Self.verb.id))
    #expect(fixture.targets.values.isEmpty)
    #expect(anchors.anchorID == nil)
    #expect(anchors.followsBottom)
  }

  /// A production change that fails this test: a run while the list cannot
  /// move up jumps. No report clears the anchor of such a jump, so the list
  /// stops following the bottom.
  @Test func aRunAtTheTopEdgeKeepsNoAnchor() throws {
    let fixture = PromptJumpTests.makeFixture()
    let anchors = try #require(fixture.target.anchors)
    anchors.noteFirstLoadedItem(fixture.session.transcript[0].rowKey)
    anchors.noteTopEdge(true)

    try #require(fixture.base.system.perform(Self.verb.id))

    #expect(fixture.targets.values.isEmpty)
    #expect(anchors.anchorID == nil)
  }

  // MARK: - Run

  /// A production change that fails this test: the verb loads the earlier
  /// items and goes to the first item of the transcript, or it does not
  /// keep the item as the anchor of the manager.
  @Test func theRunScrollsToTheFirstLoadedItem() throws {
    let fixture = PromptJumpTests.makeFixture()
    let anchors = try #require(fixture.target.anchors)
    let firstLoaded = fixture.session.transcript[3].rowKey
    anchors.noteFirstLoadedItem(firstLoaded)

    try #require(fixture.base.system.perform(Self.verb.id))

    #expect(fixture.targets.values == [.item(firstLoaded)])
    #expect(anchors.anchorID == firstLoaded)
  }

  /// A production change that fails this test: with no first loaded item
  /// from the list, such as a list of the host, the verb goes nowhere.
  @Test func aListThatReportedNoFirstItemGoesToTheFirstItemOfTheTranscript() throws {
    let fixture = PromptJumpTests.makeFixture()

    try #require(fixture.base.system.perform(Self.verb.id))

    #expect(fixture.targets.values == [.item(fixture.session.transcript[0].rowKey)])
  }

  /// A production change that fails this test: after the conversation view
  /// goes away, the manager keeps the first loaded item or the top edge of
  /// that view. A later list of the host that gives no first loaded item
  /// then gets the stale item, or no jump.
  @Test func aListAfterTheConversationWentAwayGoesToTheFirstItemOfTheTranscript() throws {
    let fixture = PromptJumpTests.makeFixture()
    let anchors = try #require(fixture.target.anchors)
    anchors.noteFirstLoadedItem(fixture.session.transcript[3].rowKey)
    anchors.noteTopEdge(true)

    anchors.forgetLoadedRows()
    try #require(fixture.base.system.perform(Self.verb.id))

    #expect(!anchors.reportsFirstLoadedItem)
    #expect(anchors.firstLoadedItemID == nil)
    #expect(fixture.targets.values == [.item(fixture.session.transcript[0].rowKey)])
  }

  /// A production change that fails this test: a run from a focused row
  /// moves the focus, as Previous and Next Prompt do. Scroll to Top moves no
  /// focus, as Scroll to Bottom.
  @Test func aRunFromAFocusedRowMovesNoFocus() throws {
    let fixture = PromptJumpTests.makeFixture()
    let row = PromptJumpTests.rowPath(at: 4, in: fixture.session)
    fixture.focus.focused = row

    try #require(fixture.base.system.registry.perform(Self.verb.id, at: row))

    #expect(fixture.targets.values == [.item(fixture.session.transcript[0].rowKey)])
    #expect(fixture.focus.waits.isEmpty)
    #expect(fixture.focus.moves.isEmpty)
    #expect(fixture.target.promptFocus == nil)
  }

  // MARK: - First loaded row

  /// A production change that fails this test: the list gives the manager
  /// the first item of the transcript while it loaded only the last pages,
  /// so Scroll to Top loads each page.
  @Test func theFirstLoadedRowIsTheFirstRowOfTheLoadedPages() {
    let entries = PromptJumpTests.makeSession().transcript
    let keys = entries.map(\.rowKey)

    #expect(ConversationLayout.firstLoadedRowKey(in: entries, pageSize: 3, pageCount: 1) == keys[4])
    #expect(ConversationLayout.firstLoadedRowKey(in: entries, pageSize: 3, pageCount: 2) == keys[1])
    #expect(ConversationLayout.firstLoadedRowKey(in: entries, pageSize: 3, pageCount: 3) == keys[0])
    #expect(ConversationLayout.firstLoadedRowKey(in: [], pageSize: 3, pageCount: 1) == nil)
  }

  /// A production change that fails this test: the list reads the top edge
  /// from the offset with no top inset, so under a top bar the top edge is
  /// never in view, and Scroll to Top jumps at the top.
  @Test func theTopEdgeIsInViewAtTheNegativeOfTheTopInset() {
    let tolerance = ScrollAnchorManager.defaultTolerance
    // An example top inset: the height of a bar over the top of the list.
    let inset: CGFloat = 52

    #expect(ConversationLayout.showsTopEdge(offset: -inset, topInset: inset, tolerance: tolerance))
    #expect(ConversationLayout.showsTopEdge(offset: tolerance - inset, topInset: inset, tolerance: tolerance))
    #expect(!ConversationLayout.showsTopEdge(offset: tolerance + 1 - inset, topInset: inset, tolerance: tolerance))
  }
}
