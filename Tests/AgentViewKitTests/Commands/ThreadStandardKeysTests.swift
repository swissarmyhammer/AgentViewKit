import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsUI
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// Tests for the standard Mac keys of the thread verbs Jump to Session and
/// Expand or Collapse All (decision of the user, 2026-12-07). Expand or
/// Collapse All takes the Expand All key of Notes,
/// `StandardChords.expandAll`.
///
/// A key of these verbs keeps its text meaning in a text field: while a text
/// input in the thread scope has the focus, the verb is not available, so the
/// key goes on to the text input. A text input outside the thread scope does
/// not stop the verb. The text input is a path that the seam of the target
/// gives. No test shows a window.
@MainActor struct ThreadStandardKeysTests {
  /// The segment of a composer scope in the thread scope.
  static let composerSegment = FocusSegment(kind: "composer")

  /// The path of a text input in no thread scope, such as the search field of
  /// the host.
  static let outsidePath = FocusPath.root(FocusSegment(kind: "hostSearch"))

  /// Makes a fixture of a session of two entries, with a store of the
  /// expanded items, and the text input at the path that `textInput` gives.
  ///
  /// - Parameter textInput: Gives the path of the text input that has the
  ///   focus from the path of the thread scope, or `nil` for no text input.
  /// - Returns: The fixture.
  static func expandFixture(
    textInput: @escaping (FocusPath) -> FocusPath? = { _ in nil }
  ) -> AgentCommandsTests.Fixture {
    let session = SessionModel.preview(transcript: [.user("Why?"), .agent("Because.")])
    let path = FocusPath.root(AgentCommandTarget.segment(for: session))
    return AgentCommandsTests.makeFixture(session: session) { target in
      target.expandedBlocks = ExpandedBlocksStore()
      target.textInputPath = { textInput(path) }
    }
  }

  /// The resolution of `chord` at the thread scope of `fixture`.
  ///
  /// - Parameters:
  ///   - chord: The chord.
  ///   - fixture: The fixture.
  /// - Returns: The resolution.
  static func resolve(_ chord: KeyChord, in fixture: AgentCommandsTests.Fixture) -> KeymapResolution {
    fixture.system.registry.resolveKey(chord.asSequence, mode: .cua, at: fixture.path)
  }

  // MARK: - Jump to Session

  /// A production change that fails this test: Jump to Session keeps
  /// Control-Command-O, or has no key.
  @Test func jumpToSessionIsShiftCommandO() {
    #expect(AgentKeymap.defaultChords[.jumpToSession] == ["⇧⌘O"])
  }

  /// A production change that fails this test: Shift-Command-O does not
  /// resolve to Jump to Session in the thread scope.
  @Test func shiftCommandOResolvesToJumpToSession() async throws {
    let (session, fixture, _) = try await SessionCommandsTests.open(shown: nil)
    defer { session.close() }

    #expect(
      Self.resolve("⇧⌘O", in: fixture) == .command(AgentCommandVerb.jumpToSession.id, scope: fixture.path))
  }

  /// A production change that fails this test: Jump to Session runs while a
  /// text input in the thread scope has the focus.
  @Test func jumpToSessionWithATextInputInTheThreadIsNotAvailable() async throws {
    let (session, fixture, _) = try await SessionCommandsTests.open(shown: nil)
    defer { session.close() }
    fixture.target.textInputPath = { fixture.path.appending(Self.composerSegment) }

    #expect(Self.resolve("⇧⌘O", in: fixture) == .unbound)
  }

  /// A production change that fails this test: the menu item of Jump to
  /// Session stays on while the composer of the thread has the focus. The
  /// menus read the availability of the command, and a command does not
  /// know a key from a menu item, so the menu item is off there.
  @Test func jumpToSessionInTheMenuIsOffWhileTheComposerHasTheFocus() async throws {
    let (session, fixture, _) = try await SessionCommandsTests.open(shown: nil)
    defer { session.close() }
    fixture.target.textInputPath = { fixture.path.appending(Self.composerSegment) }

    #expect(try !AgentCommandsTests.isAvailable(.jumpToSession, in: fixture))
  }

  /// A production change that fails this test: a text input outside the
  /// thread scope stops Jump to Session, so its button and its menu item
  /// show off while the user types in a field of the host.
  @Test func jumpToSessionWithATextInputOutsideTheThreadIsAvailable() async throws {
    let (session, fixture, _) = try await SessionCommandsTests.open(shown: nil)
    defer { session.close() }
    fixture.target.textInputPath = { Self.outsidePath }

    #expect(try AgentCommandsTests.isAvailable(.jumpToSession, in: fixture))
  }

  // MARK: - Expand or Collapse All

  /// A production change that fails this test: Expand or Collapse All has no
  /// key, or has two keys. The verb flips one state, so a second key, such
  /// as Collapse All (Option-Shift-Command-Left Arrow), would also expand.
  @Test func toggleExpandAllIsTheExpandAllKeyAlone() {
    #expect(AgentKeymap.defaultChords[.toggleExpandAll] == [StandardChords.expandAll])
  }

  /// A production change that fails this test: Option-Shift-Command-Right
  /// Arrow does not resolve to Expand or Collapse All in the thread scope.
  @Test func theExpandAllKeyResolvesToToggleExpandAll() {
    let fixture = Self.expandFixture()

    #expect(
      Self.resolve(StandardChords.expandAll, in: fixture)
        == .command(AgentCommandVerb.toggleExpandAll.id, scope: fixture.path))
  }

  /// A production change that fails this test: Expand or Collapse All runs
  /// while a text input in the thread scope has the focus.
  @Test func toggleExpandAllWithATextInputInTheThreadIsNotAvailable() {
    let fixture = Self.expandFixture { $0.appending(Self.composerSegment) }

    #expect(Self.resolve(StandardChords.expandAll, in: fixture) == .unbound)
  }

  /// A production change that fails this test: the reason does not tell
  /// that the focus is in a text input.
  @Test func toggleExpandAllWithATextInputInTheThreadTellsTheReason() {
    let fixture = Self.expandFixture { $0.appending(Self.composerSegment) }
    let availability = AgentCommand(verb: .toggleExpandAll, target: fixture.target, payload: nil)
      .availability(in: fixture.system.context())

    #expect(availability == .unavailable(reason: TextInputFocus.reason))
  }

  /// A production change that fails this test: a text input outside the
  /// thread scope stops Expand or Collapse All.
  @Test func toggleExpandAllWithATextInputOutsideTheThreadIsAvailable() throws {
    let fixture = Self.expandFixture { _ in Self.outsidePath }

    #expect(try AgentCommandsTests.isAvailable(.toggleExpandAll, in: fixture))
  }
}
