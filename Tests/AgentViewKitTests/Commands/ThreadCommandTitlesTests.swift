import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsUI
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// Tests for the Mac titles and the menu order of the thread verbs (HIG
/// review 3.3, card ^twkd2yt). `FindHitCommandsTests` checks the titles
/// Find Next and Find Previous.
///
/// A title names one state, as a Mac menu does: Expand All while a row is
/// collapsed, and Collapse All when each row is expanded (HIG Menus, "Toggled
/// items"). The find rows are Find Next and Find Previous (HIG The menu bar,
/// "Find"). In each pair of the View menu, Previous comes before Next (HIG
/// The menu bar, "Show Previous Tab" before "Show Next Tab"). No test shows a
/// window.
@MainActor struct ThreadCommandTitlesTests {
  /// The title of the row of `verb` that the menus and the palette show at
  /// the thread scope of `fixture`.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - fixture: The fixture.
  /// - Returns: The title.
  /// - Throws: An error when the registry has no row of the verb.
  static func rowTitle(of verb: AgentCommandVerb, in fixture: AgentCommandsTests.Fixture) throws -> String {
    try #require(fixture.system.registry.eligible(path: fixture.path).first { $0.id == verb.id }).title
  }

  // MARK: - Titles

  /// A production change that fails this test: Focus Composer keeps a title
  /// that is not the Mac title of a focus move (Xcode: Move Focus to Editor).
  @Test func focusComposerIsMoveFocusToComposer() {
    #expect(AgentCommandVerb.focusComposer.title == "Move Focus to Composer")
  }

  /// A production change that fails this test: the row of the toggle names
  /// both states, or names Collapse All while a row is collapsed.
  @Test func toggleExpandAllIsExpandAllWhileARowIsCollapsed() throws {
    let fixture = ThreadStandardKeysTests.expandFixture()

    #expect(try Self.rowTitle(of: .toggleExpandAll, in: fixture) == "Expand All")
  }

  /// A production change that fails this test: the row of the toggle does
  /// not change to Collapse All when each row is expanded.
  @Test func toggleExpandAllIsCollapseAllWhenEachRowIsExpanded() throws {
    let fixture = ThreadStandardKeysTests.expandFixture()
    #expect(fixture.system.perform(AgentCommandVerb.toggleExpandAll.id))

    #expect(try Self.rowTitle(of: .toggleExpandAll, in: fixture) == "Collapse All")
  }

  // MARK: - Order

  /// A production change that fails this test: Next Prompt comes before
  /// Previous Prompt in the View menu.
  @Test func previousPromptIsBeforeNextPromptInTheViewMenu() throws {
    let previous = try #require(AgentCommandVerb.jumpToPrevious.menu)
    let next = try #require(AgentCommandVerb.jumpToNext.menu)

    #expect(previous.group == next.group && previous.order < next.order)
  }

  /// A production change that fails this test: Next Request comes before
  /// Previous Request in the View menu.
  @Test func previousRequestIsBeforeNextRequestInTheViewMenu() throws {
    let previous = try #require(AgentCommandVerb.previousRequest.menu)
    let next = try #require(AgentCommandVerb.nextRequest.menu)

    #expect(previous.group == next.group && previous.order < next.order)
  }

  /// A production change that fails this test: Next Prompt comes before
  /// Previous Prompt in the context menu of a message.
  @Test func previousPromptIsBeforeNextPromptInTheContextMenu() throws {
    let previous = try #require(AgentCommandVerb.jumpToPrevious.contextMenu)
    let next = try #require(AgentCommandVerb.jumpToNext.contextMenu)

    #expect(previous.group == next.group && previous.order < next.order)
  }
}
