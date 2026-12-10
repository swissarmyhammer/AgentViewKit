@testable import AgentViewKit
import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import Testing

/// Tests for the keys of the composer (``ComposerCommandRegistration``): the
/// registry of a thread scope and of the scope of the composer in it, as the
/// mounts write them.
///
/// The composer scope is the scope of the editor of the composer
/// (`agentControl:prompt-editor`). Each test resolves or runs a key at that
/// path, as the key router does for a focus in the editor, with no view.
/// The session is a preview model whose state `apply(_:)` folds at once, and
/// the composer is a hook that counts its submits. No test waits.
@MainActor struct ComposerCommandRegistrationTests {
  /// The objects of one test: the registry, the paths and the count of the
  /// submits of the composer.
  struct Fixture {
    /// The registry with the thread scope and the composer scope.
    var registry: CommandRegistry
    /// The path of the thread scope.
    let thread: FocusPath
    /// The path of the composer scope.
    let composer: FocusPath
    /// The session model of the thread.
    let session: SessionModel
    /// The count of the submits of the composer.
    let submits: CallCounter
    /// The target of the thread scope.
    let target: AgentCommandTarget
  }

  /// Makes a thread scope and the composer scope in it, with a session in
  /// `state` and a composer that has a draft when `hasDraft` is `true`.
  ///
  /// - Parameters:
  ///   - state: The state of the session.
  ///   - hasDraft: Whether the composer has a draft to send.
  /// - Returns: The fixture.
  static func makeFixture(state: StateUpdate, hasDraft: Bool = true) -> Fixture {
    let session = SessionModel.preview(requestSender: PreviewSessionRequestSender())
    session.apply(.stateUpdate(state))
    let submits = CallCounter()
    let target = AgentCommandTarget()
    target.session = session
    target.composer = AgentComposerHook(
      owner: ObjectIdentifier(target), canSubmit: { hasDraft },
      submit: {
        submits.count += 1
        return nil
      },
      load: { _ in }, focus: { true }, isEditing: { true }, leave: { true })
    target.firstResponder = { NSTextView() }
    let thread = FocusPath.root(AgentCommandTarget.segment(for: session))
    let composer = thread.appending(AgentScopeKind.control(EditorKitPromptEditor.identifier))
    var registry = CommandRegistry()
    AgentCommandRegistration.register(target, at: thread, into: &registry)
    // The `.commandScope` of the editor gives the scope node of the
    // composer in a view; the registry of the test writes it.
    registry.tree = registry.tree.merging(nil, by: .scope, at: composer)
    ComposerCommandRegistration.register(target, at: composer, into: &registry)
    return Fixture(
      registry: registry, thread: thread, composer: composer, session: session, submits: submits,
      target: target)
  }

  /// The running state: a turn runs.
  static let running = StateUpdate.running(RunningStateUpdate())

  /// The idle state: no turn runs.
  static let idle = StateUpdate.idle(IdleStateUpdate())

  /// Resolves `chord` in the CUA keymap at the composer scope.
  ///
  /// - Parameters:
  ///   - chord: The chord.
  ///   - fixture: The fixture.
  /// - Returns: The resolution.
  static func resolve(_ chord: KeyChord, in fixture: Fixture) -> KeymapResolution {
    fixture.registry.resolveKey(chord.asSequence, mode: .cua, at: fixture.composer)
  }

  // MARK: - Return

  @Test func returnIsTheDefaultActionOfTheComposer() {
    let fixture = Self.makeFixture(state: Self.idle)

    #expect(
      Self.resolve(StandardChords.submit, in: fixture) == .role(.defaultAction, scope: fixture.composer))
  }

  @Test func returnRunsSendMessage() {
    let fixture = Self.makeFixture(state: Self.idle)

    #expect(fixture.registry.performKey(StandardChords.submit.asSequence, mode: .cua, at: fixture.composer))
    #expect(fixture.submits.count == 1)
  }

  @Test func theDefaultActionOfTheComposerIsSendMessage() throws {
    let fixture = Self.makeFixture(state: Self.idle)

    let action = try #require(fixture.registry.availableRole(.defaultAction, from: fixture.composer))
    #expect(action.command.id == AgentCommandVerb.send.id)
  }

  // MARK: - Command-Return

  @Test func commandReturnIsSendNowWhileATurnRuns() {
    let fixture = Self.makeFixture(state: Self.running)

    #expect(
      Self.resolve(StandardChords.submitNow, in: fixture)
        == .command(AgentCommandVerb.sendNow.id, scope: fixture.composer))
  }

  @Test func commandReturnRunsSendNowWhileATurnRuns() {
    let fixture = Self.makeFixture(state: Self.running)

    #expect(fixture.registry.performKey(StandardChords.submitNow.asSequence, mode: .cua, at: fixture.composer))
    #expect(fixture.submits.count == 1)
  }

  /// Send Now is not available while no turn runs, so Command-Return goes
  /// on to the default action, Send Message.
  @Test func commandReturnIsTheDefaultActionWhileNoTurnRuns() {
    let fixture = Self.makeFixture(state: Self.idle)

    #expect(
      Self.resolve(StandardChords.submitNow, in: fixture) == .role(.defaultAction, scope: fixture.composer))
  }

  // MARK: - Stop

  @Test func commandPeriodIsStopInTheComposer() {
    let fixture = Self.makeFixture(state: Self.running)

    #expect(
      Self.resolve(StandardChords.stop, in: fixture)
        == .command(AgentCommandVerb.cancel.id, scope: fixture.composer))
  }

  /// Esc in the editor of the composer is Leave Composer: it leaves the
  /// editor, and the draft stays (D137 (d)). It does not stop the turn.
  @Test func escapeInTheEditorIsLeaveComposerWhileATurnRuns() {
    let fixture = Self.makeFixture(state: Self.running)

    #expect(
      Self.resolve(.escape, in: fixture)
        == .command(AgentCommandVerb.leaveComposer.id, scope: fixture.composer))
  }

  /// A control in the scope of the composer, such as the Stop button in the
  /// scope of a host, is outside the text input: Esc there goes on to Stop
  /// of the thread.
  @Test func escapeInANestedControlGoesOnToStop() {
    let fixture = Self.makeFixture(state: Self.running)
    let button = fixture.composer.appending(AgentScopeKind.control(DefaultPromptAccessory.stopIdentifier))

    #expect(
      fixture.registry.resolveKey(KeySequence(.escape), mode: .cua, at: button)
        == .command(AgentCommandVerb.cancel.id, scope: fixture.thread))
  }

  // MARK: - Groups and read-only sessions

  /// A production change that fails this test: the composer registers a
  /// verb of a group that the host turns off.
  @Test(arguments: [AgentCommandVerb.send, .sendNow])
  func aComposeVerbIsNotAtTheComposerScopeWhileTheHostTurnsTheGroupOff(_ verb: AgentCommandVerb) {
    var fixture = Self.makeFixture(state: Self.running)

    ComposerCommandRegistration.register(
      fixture.target, at: fixture.composer, into: &fixture.registry, groupsOff: [.compose])

    #expect(fixture.registry.definition(for: verb.id, at: fixture.composer) == nil)
  }

  /// Leave Composer is how a text input is left (D137 (d)), not a verb of
  /// the group `compose`: with that group off and Stop on, Esc in the editor
  /// still leaves the composer, and does not go on to Stop.
  ///
  /// A production change that fails this test: the Esc of the composer
  /// goes with the group `compose`.
  @Test func escapeIsLeaveComposerWhileTheHostTurnsTheComposeGroupOff() {
    var fixture = Self.makeFixture(state: Self.running)

    ComposerCommandRegistration.register(
      fixture.target, at: fixture.composer, into: &fixture.registry, groupsOff: [.compose])

    #expect(
      Self.resolve(.escape, in: fixture)
        == .command(AgentCommandVerb.leaveComposer.id, scope: fixture.composer))
  }

  /// A production change that fails this test: the composer of a read-only
  /// thread with the composer of the host registers Stop, which the thread
  /// scope does not register (TestudoApp D208 (i)).
  @Test func stopIsNotAtTheComposerScopeOfAReadOnlySession() {
    let target = AgentCommandTarget()
    target.session = ReadOnlyThreadTests.readOnlyModel()
    target.hostComposer = ThreadComposerTests.route(to: ThreadComposerTests.HostRecord())
    let composer = FocusPath.root(AgentScopeKind.control(EditorKitPromptEditor.identifier))
    var registry = CommandRegistry()

    ComposerCommandRegistration.register(target, at: composer, into: &registry)

    #expect(registry.definition(for: AgentCommandVerb.cancel.id, at: composer) == nil)
  }

  // MARK: - Teardown

  @Test func theDeregistrationRemovesTheCommandsOfTheComposer() {
    var fixture = Self.makeFixture(state: Self.running)

    ComposerCommandRegistration.deregister(at: fixture.composer, from: &fixture.registry)

    #expect(fixture.registry.definitions(at: fixture.composer).isEmpty)
  }

  @Test func theDeregistrationRemovesTheEscapeOfTheComposer() {
    var fixture = Self.makeFixture(state: Self.running)

    ComposerCommandRegistration.deregister(at: fixture.composer, from: &fixture.registry)

    #expect(
      Self.resolve(.escape, in: fixture) == .command(AgentCommandVerb.cancel.id, scope: fixture.thread))
  }
}
