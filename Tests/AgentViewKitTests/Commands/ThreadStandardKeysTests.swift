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
/// A key of these verbs keeps its text meaning in a text field: the
/// definition of each verb has `keysYieldToTextInput`, so while an editable
/// text view has the focus, the key router of EditorKit gives the key to the
/// text view first. The availability of the verb does not change, so a menu
/// click and the palette run it also while the composer has the focus
/// (decision of the coordinator, 2026-12-08). No test shows a window.
@MainActor struct ThreadStandardKeysTests {
  /// The segment of a composer scope in the thread scope.
  static let composerSegment = FocusSegment(kind: "composer")

  /// Makes a fixture of a session of two entries, with a store of the
  /// expanded items.
  ///
  /// - Returns: The fixture.
  static func expandFixture() -> AgentCommandsTests.Fixture {
    let session = SessionModel.preview(transcript: [.user("Why?"), .agent("Because.")])
    return AgentCommandsTests.makeFixture(session: session) { target in
      target.expandedBlocks = ExpandedBlocksStore()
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

  /// Tells if the key router gives `chord` to an editable text view in the
  /// composer of the thread of `fixture`, before the command of the chord.
  ///
  /// - Parameters:
  ///   - chord: The chord.
  ///   - fixture: The fixture.
  /// - Returns: `true` when the key goes to the text view first.
  static func yieldsToTheComposer(_ chord: KeyChord, in fixture: AgentCommandsTests.Fixture) -> Bool {
    fixture.system.registry.keyYieldsToTextInput(
      chord.asSequence, at: fixture.path.appending(composerSegment))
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

  /// A production change that fails this test: Shift-Command-O does not go
  /// to the text view of the composer first, so the key runs Jump to Session
  /// while the user types.
  @Test func shiftCommandOGoesToTheComposerFirst() async throws {
    let (session, fixture, _) = try await SessionCommandsTests.open(shown: nil)
    defer { session.close() }

    #expect(Self.yieldsToTheComposer("⇧⌘O", in: fixture))
  }

  /// A production change that fails this test: the menu item of Jump to
  /// Session is off while the composer of the thread has the focus. The key
  /// yields to the text view, and the availability does not change, so a
  /// menu click and the palette run the verb.
  @Test func jumpToSessionInTheMenuIsOnWhileTheComposerHasTheFocus() async throws {
    let (session, fixture, _) = try await SessionCommandsTests.open(shown: nil)
    defer { session.close() }
    let availability = fixture.system.registry.availability(
      of: AgentCommandVerb.jumpToSession.id, at: fixture.path.appending(Self.composerSegment))

    #expect(availability.isAvailable)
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

  /// A production change that fails this test: the Expand All key does not
  /// go to the text view of the composer first.
  @Test func theExpandAllKeyGoesToTheComposerFirst() {
    let fixture = Self.expandFixture()

    #expect(Self.yieldsToTheComposer(StandardChords.expandAll, in: fixture))
  }

  /// A production change that fails this test: the menu item of Expand or
  /// Collapse All is off while the composer of the thread has the focus.
  @Test func toggleExpandAllInTheMenuIsOnWhileTheComposerHasTheFocus() {
    let fixture = Self.expandFixture()
    let availability = fixture.system.registry.availability(
      of: AgentCommandVerb.toggleExpandAll.id, at: fixture.path.appending(Self.composerSegment))

    #expect(availability.isAvailable)
  }

  /// A production change that fails this test: a verb that has no text
  /// meaning rule gives its key to the text view, so the key does nothing in
  /// a field. Find Next Hit keeps its own rule (D133).
  @Test func onlyTheTextInputVerbsYieldTheirKeys() {
    #expect(AgentKeymap.textInputVerbs == [.jumpToSession, .toggleExpandAll])
    for verb in AgentCommandVerb.allCases {
      #expect(verb.presentation.keysYieldToTextInput == AgentKeymap.textInputVerbs.contains(verb))
    }
  }
}
