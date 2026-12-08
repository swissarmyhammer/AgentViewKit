import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsUI
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// Tests for the standard Mac keys of a side card (decision of the user,
/// 2026-12-07): Close is Escape and Command-W.
///
/// Open gets no Command-O: a file chip of a tool call in the card is an
/// attachment scope in the scope of the card, and Command-O is Open of that
/// file. Two commands in one chain of scopes do not share a key.
///
/// Each test registers the verbs with ``SideCardRegistration`` in a registry
/// with no window (``SideCardCommandsTests/makeFixture(fork:hostSends:groupsOff:)``).
@MainActor struct SideCardStandardKeysTests {
  /// The resolution of `chord` at the scope of the card of `fixture`.
  ///
  /// - Parameters:
  ///   - chord: The chord.
  ///   - fixture: The fixture.
  /// - Returns: The resolution.
  static func resolve(_ chord: KeyChord, in fixture: SideCardCommandsTests.Fixture) -> KeymapResolution {
    fixture.registry.resolveKey(chord.asSequence, mode: .cua, at: fixture.path)
  }

  /// A production change that fails this test: Command-W does not resolve
  /// to Close in the scope of the card.
  @Test func commandWResolvesToClose() {
    let fixture = SideCardCommandsTests.makeFixture()

    #expect(
      Self.resolve("⌘W", in: fixture) == .command(SideCardVerb.closeSideCard.id, scope: fixture.path))
  }

  /// A production change that fails this test: Command-W does not run the
  /// Close action of the host.
  @Test func commandWClosesTheCard() {
    let fixture = SideCardCommandsTests.makeFixture()

    _ = fixture.registry.performKey(AgentKeymap.close.asSequence, mode: .cua, at: fixture.path)

    #expect(fixture.log.closes == 1)
  }

  /// A production change that fails this test: Command-W takes the place of
  /// Escape in the menu, so the menu shows Command-W.
  @Test func escapeStaysTheKeyThatTheMenuShows() {
    #expect(SideCardVerb.closeSideCard.key == .escape)
  }

  /// A production change that fails this test: Command-W binds outside the
  /// card, so it no longer closes the window there.
  @Test func commandWIsNotTakenAtTheThread() {
    let fixture = SideCardCommandsTests.makeFixture()

    #expect(
      fixture.registry.resolveKey(AgentKeymap.close.asSequence, mode: .cua, at: SideCardCommandsTests.threadPath)
        == .unbound)
  }

  /// A production change that fails this test: Open of the card gets
  /// Command-O, which an attachment scope in the card also binds.
  @Test func commandOIsNotTakenAtTheCard() {
    let fixture = SideCardCommandsTests.makeFixture()

    #expect(Self.resolve(AgentKeymap.open, in: fixture) == .unbound)
  }

  /// A production change that fails this test: Command-W closes the card
  /// while a text input in the card has the focus.
  @Test func commandWWithATextInputInTheCardIsNotTaken() {
    let fixture = SideCardCommandsTests.makeFixture()
    fixture.target.textInputPath = { fixture.path }

    #expect(Self.resolve(AgentKeymap.close, in: fixture) == .unbound)
  }

  /// A production change that fails this test: a text input outside the
  /// card, such as the composer, stops the Close button of the card.
  @Test func closeWithATextInputOutsideTheCardIsAvailable() {
    let fixture = SideCardCommandsTests.makeFixture()
    fixture.target.textInputPath = { SideCardCommandsTests.threadPath }

    #expect(
      Self.resolve(AgentKeymap.close, in: fixture) == .command(SideCardVerb.closeSideCard.id, scope: fixture.path))
  }

  /// A production change that fails this test: the group of the side card
  /// is off, and Command-W still closes the card.
  @Test func aGroupThatIsOffBindsNoCommandW() {
    let fixture = SideCardCommandsTests.makeFixture(groupsOff: [.sideCard])

    #expect(Self.resolve(AgentKeymap.close, in: fixture) == .unbound)
  }
}
