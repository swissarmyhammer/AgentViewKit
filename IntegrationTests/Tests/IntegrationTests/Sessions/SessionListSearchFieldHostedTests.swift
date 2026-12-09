import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACP
import SwiftUI
import Testing

@testable import AgentViewKit

/// Hosted tests of the search field of a ``SessionListView``: a one-line
/// EditorKit field (`SingleLineField`) in a root command scope, so the window
/// has its undo stack.
///
/// The field carries ``SessionListView/searchIdentifier`` on its text view.
/// Typing filters the rows, and Return submits nothing and keeps the query.
/// Esc (Cancel Edit) puts back the query of the focus-in (EditorKit commits
/// the edit with `.cancel`, then runs the `nav.drillOut` of the host). `edit.undo` of the
/// window takes the typing out. The field reads its placeholder as its label
/// and as its hint.
@Suite(.serialized, .hostedSerially) @MainActor struct SessionListSearchFieldHostedTests {
  /// The query that the tests type. It matches the working directory of
  /// the closed session alone.
  static let query = "docs"

  /// The text that the empty search field shows, the label of the field,
  /// and the hint of the empty field.
  static let placeholder = "Search"

  /// The row identifiers of the first page, in list order.
  static let allRows = [
    SessionPickerConnectionModelHostedTests.row(ScriptedSession.sessionID),
    SessionPickerConnectionModelHostedTests.row(
      SessionPickerConnectionModelHostedTests.closedSessionID),
  ]

  /// The row identifiers that ``query`` keeps.
  static let matchingRows = [
    SessionPickerConnectionModelHostedTests.row(
      SessionPickerConnectionModelHostedTests.closedSessionID)
  ]

  /// Shows the picker of `session` in the root command scope of a new
  /// command system, under the key router of a host
  /// (`.commandKeyRouting()`), and waits until the picker reports the end of
  /// its first refresh.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - presses: The recorder of the press reports of the picker.
  /// - Returns: The window of the picker.
  /// - Throws: An issue when the window has no undo stack.
  static func mount(
    _ session: ScriptedSession, presses: ReportRecorder<String> = ReportRecorder()
  ) async throws -> MountedThread<some View> {
    let system = CommandSystem()
    let calls = ReportRecorder<String?>()
    let picker = SessionListView(connection: session.connection) { _ in }
      .environment(\.sessionListCallReport, calls.report)
      .environment(\.sessionListPressReport, presses.report)
    let harness = HostedViewHarness(
      picker.commandScope(segment: SingleLineFieldChecks.hostSegment).commandKeyRouting().commandSystem(system),
      size: SessionPickerConnectionModelHostedTests.listSize)
    await harness.renderAfter { !calls.values.isEmpty }
    return try SingleLineFieldChecks.window(of: harness, system: system)
  }

  /// The row identifiers that the picker shows.
  ///
  /// - Parameter window: The window of the picker.
  /// - Returns: The identifiers, in view order.
  static func rows(in window: MountedThread<some View>) -> [String] {
    SessionPickerConnectionModelHostedTests.rowIdentifiers(in: window.harness)
  }

  @Test func theTextViewOfTheSearchFieldAloneCarriesTheSearchIdentifier() async throws {
    let session = try await SessionPickerConnectionModelHostedTests.openSession()
    defer { session.close() }
    let window = try await Self.mount(session)
    defer { window.harness.close() }

    try SingleLineFieldChecks.expectOneTextViewCarries(
      SessionListView.searchIdentifier, in: window.harness)
    #expect(
      window.harness.element(identifier: SessionListView.searchIdentifier)?.label
        == Self.placeholder)
  }

  /// EditorKit gives the empty field its placeholder as the accessibility
  /// hint (`.editorPlaceholder(_:)`).
  @Test func theEmptySearchFieldReadsItsPlaceholderAsItsHint() async throws {
    let session = try await SessionPickerConnectionModelHostedTests.openSession()
    defer { session.close() }
    let window = try await Self.mount(session)
    defer { window.harness.close() }

    let hint = try SingleLineFieldChecks.hint(
      ofFieldWith: SessionListView.searchIdentifier, in: window.harness)

    #expect(hint == Self.placeholder)
  }

  /// The search sends no request, so Return has nothing to submit: it
  /// presses no button, inserts no line, and keeps the query and the
  /// filtered rows.
  @Test func returnInTheSearchFieldKeepsTheQueryAndPressesNothing() async throws {
    let session = try await SessionPickerConnectionModelHostedTests.openSession()
    defer { session.close() }
    let presses = ReportRecorder<String>()
    let window = try await Self.mount(session, presses: presses)
    defer { window.harness.close() }
    let textView = try SingleLineFieldChecks.type(
      Self.query, intoFieldWith: SessionListView.searchIdentifier, in: window.harness)

    try window.harness.sendKey(.return)

    #expect(textView.string == Self.query)
    #expect(Self.rows(in: window) == Self.matchingRows)
    #expect(presses.values.isEmpty)
  }

  /// Esc commits the edit with `.cancel` and puts back the query of the
  /// focus-in: an empty query, so the list shows all the rows again.
  @Test func escapeInTheSearchFieldPutsBackTheQueryAndShowsAllTheRows() async throws {
    let session = try await SessionPickerConnectionModelHostedTests.openSession()
    defer { session.close() }
    let presses = ReportRecorder<String>()
    let window = try await Self.mount(session, presses: presses)
    defer { window.harness.close() }

    let textView = try SingleLineFieldChecks.type(
      Self.query, intoFieldWith: SessionListView.searchIdentifier, in: window.harness,
      thenPress: .escape)

    #expect(textView.string.isEmpty)
    #expect(Self.rows(in: window) == Self.allRows)
    #expect(presses.values.isEmpty)
  }

  /// On an agent that serves the session Trash, Delete and Command-Delete in
  /// the search field keep their text meaning: the field text after each key
  /// is the same as on an agent with no Trash. The keys go through the key
  /// router of the window, as key events. Move to Trash does not run, and no
  /// `_sah/session/trash` goes out.
  ///
  /// A production change that fails this test: Move to Trash takes Delete
  /// or Command-Delete from the search field.
  @Test func deleteAndCommandDeleteInTheSearchFieldKeepTheirTextMeaning() async throws {
    let withNoTrash = try await Self.textsAfterTheDeleteKeys(initialize: nil)
    let withTrash = try await Self.textsAfterTheDeleteKeys(initialize: SessionTrashFixtures.initializeResult)

    #expect(withNoTrash.texts.first == "doc")
    #expect(withTrash.texts == withNoTrash.texts)
    #expect(withTrash.canTrash)
    #expect(withTrash.trashRequests == 0)
    #expect(withTrash.presses.isEmpty)
  }

  /// What one picker in a window with the key router of EditorKit does with
  /// Delete and then Command-Delete in its search field, after ``query``.
  ///
  /// - Parameter initialize: The `initialize` result of the agent, or `nil`
  ///   for the result of ``ScriptedSession``, with no Trash.
  /// - Returns: The field text after each key, whether the agent serves the
  ///   Trash, the count of `_sah/session/trash` requests and the presses.
  static func textsAfterTheDeleteKeys(initialize: String?) async throws
    -> (texts: [String], canTrash: Bool, trashRequests: Int, presses: [String])
  {
    let session = try await SessionPickerConnectionModelHostedTests.openSession(initialize: initialize)
    defer { session.close() }
    let system = CommandSystem()
    let calls = ReportRecorder<String?>()
    let presses = ReportRecorder<String>()
    let picker = SessionListView(connection: session.connection) { _ in }
      .environment(\.sessionListCallReport, calls.report)
      .environment(\.sessionListPressReport, presses.report)
    let harness = HostedViewHarness(
      picker.commandScope(segment: SingleLineFieldChecks.hostSegment).commandKeyRouting().commandSystem(system),
      size: SessionPickerConnectionModelHostedTests.listSize)
    defer { harness.close() }
    await harness.renderAfter { !calls.values.isEmpty }

    let textView = try SingleLineFieldChecks.type(
      Self.query, intoFieldWith: SessionListView.searchIdentifier, in: harness, thenPress: .delete)
    harness.render()
    let afterDelete = textView.string
    try harness.sendKey(.delete, modifiers: .command)
    harness.render()
    return (
      [afterDelete, textView.string], session.connection.canTrashSessions,
      session.agent.messages(method: "_sah/session/trash").count, presses.values
    )
  }

  @Test func theWindowUndoTakesTheTypingOutOfTheSearchField() async throws {
    let session = try await SessionPickerConnectionModelHostedTests.openSession()
    defer { session.close() }
    let window = try await Self.mount(session)
    defer { window.harness.close() }

    let textView = try await SingleLineFieldChecks.typeAndUndoAll(
      Self.query, intoFieldWith: SessionListView.searchIdentifier, in: window)

    #expect(textView.string.isEmpty)
    #expect(Self.rows(in: window) == Self.allRows)
    #expect(!window.stack.canUndo)
  }
}
