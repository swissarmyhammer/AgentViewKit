@testable import AgentViewKit
import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsTestSupport
import EditorCommandsUI
import EditorTestSupport
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient
import Testing

/// A count of the calls to a test closure.
final class CallCounter {
  /// The number of calls.
  var count = 0
}

/// Tests for the agent commands through the EditorKit headless harness:
/// registration, eligibility, dispatch, and the default keymap.
///
/// A test that waits for the agent waits with `ObservationWait.until` on a
/// value of the session model, of the scripted agent, or of the request
/// sender of a preview model that the frame is certain to change, with no
/// clock.
@MainActor struct AgentCommandsTests {
  /// The text that the send tests send.
  static let message = "Hello"

  /// The number of verbs of the kit. The registration of a thread scope
  /// makes one definition for each verb, and no EditorKit Cancel.
  static let verbCount = 36

  /// The number of turns that ``sendTurns(to:)`` sends.
  static let turnCount = 3

  /// The JSON-RPC id of the second permission request of the reject test.
  static let secondRequestID = 101

  /// The comment of the reject test.
  static let comment = "Use the test file."

  /// A text block that is only for the assistant.
  static let assistantOnlyText = #"{"type":"text","text":"Hidden.","annotations":{"audience":["assistant"]}}"#

  /// A fork action of the host that does nothing, so that the scope
  /// registers each verb of the kit, Fork from Here too.
  static let forkAction = ForkFromHereAction(unavailableReason: nil) { _ in }

  /// The objects of one harness test.
  struct Fixture {
    /// The target of the scope.
    let target: AgentCommandTarget
    /// The harness with the scope.
    let system: CommandSystemHarness
    /// The path of the scope.
    let path: FocusPath
  }

  /// One item scope in the scope of a fixture: the segment of the item and its
  /// live subject, as the view of the item gives them.
  nonisolated struct Item: Sendable {
    /// The segment of the item, such as `agentMessage:<rowKey>`.
    let segment: FocusSegment
    /// The live object of the item.
    let subject: any Sendable
  }

  /// The item scope of each message entry of `session`, as each message row
  /// gives it.
  ///
  /// - Parameter session: The session model.
  /// - Returns: One item for each user message entry and agent message entry.
  static func messageItems(of session: SessionModel) -> [Item] {
    session.transcript.compactMap { entry in
      switch entry {
      case .userMessage, .agentMessage: Item(segment: AgentScopeKind.message(rowKey: entry.rowKey), subject: entry)
      default: nil
      }
    }
  }

  /// The item scope of each pending permission request of `session`, as each
  /// request card gives it.
  ///
  /// - Parameter session: The session model.
  /// - Returns: One item for each pending permission request.
  static func requestItems(of session: SessionModel) -> [Item] {
    session.pendingPermissions.map { Item(segment: AgentScopeKind.request($0.id), subject: $0) }
  }

  /// The list scope of the thread that holds an item scope, as the views
  /// give it: a request card and an elicitation card are in the request
  /// deck, a crumb of the session path is in the thread scope itself, and
  /// each other item is in the transcript.
  ///
  /// - Parameter item: The segment of the item.
  /// - Returns: The list scope.
  static func listScope(of item: FocusSegment) -> AgentKeyScope {
    switch item.kind {
    case AgentScopeKind.request, AgentScopeKind.elicitation: .requestDeck
    case FocusSegment.editorBreadcrumbKind: .thread
    default: .transcript
    }
  }

  /// The path of an item scope in the thread scope at `thread`, in its list
  /// scope (``listScope(of:)``).
  ///
  /// - Parameters:
  ///   - item: The segment of the item.
  ///   - thread: The path of the thread scope.
  /// - Returns: The path.
  static func itemPath(_ item: FocusSegment, inThreadAt thread: FocusPath) -> FocusPath {
    listScope(of: item).path(inThreadAt: thread).appending(item)
  }

  /// The bindings that the registration of the thread scope makes at
  /// `scope` (``AgentCommandRegistration/register(_:at:into:groupsOff:configValues:configValueStyle:)``):
  /// the definitions, the secondary keys and the copy roles.
  ///
  /// - Parameters:
  ///   - scope: The scope of the thread.
  ///   - target: The target of the thread scope.
  /// - Returns: The bindings.
  static func bindings(at scope: AgentKeyScope, for target: AgentCommandTarget) -> [ScopeBinding] {
    let verbs = AgentCommandVerb.allCases.filter(target.registers).filter { verb in
      scope == .thread || AgentKeymap.defaultKeys[verb]?.scope == scope
    }
    let keys = AgentKeymap.secondaryBindings.filter { $0.scope == scope && target.registers($0.verb) }
    let roles = AgentCommandRegistration.copyRoleBinding(at: scope, for: target).map { [ScopeBinding.role(.copy, $0)] }
    return verbs.map { .command(AgentCommand.definition(of: $0, for: target)) }
      + keys.map { .key(KeySequence(canonical: $0.chord.rawValue), .command($0.verb.id), $0.mode) }
      + (roles ?? [])
  }

  /// Makes a harness with one agent command scope for `session`, with its
  /// list scopes.
  ///
  /// - Parameters:
  ///   - session: The session model of the scope.
  ///   - items: The item scopes in the scope, each with its live subject. Each
  ///     item is in its list scope (``listScope(of:)``).
  ///   - configure: Changes to the target before the test.
  /// - Returns: The fixture, focused at the scope.
  static func makeFixture(
    session: SessionModel,
    items: [Item] = [],
    configure: (AgentCommandTarget) -> Void = { _ in }
  ) -> Fixture {
    let target = AgentCommandTarget()
    target.session = session
    configure(target)
    let segment = AgentCommandTarget.segment(for: session)
    let lists = AgentKeyScope.allCases.compactMap { scope in scope.segment.map { (scope, $0) } }
    let system = CommandSystemHarness {
      Scope(segment, bindings: bindings(at: .thread, for: target)) {
        for item in items where listScope(of: item.segment) == .thread {
          Scope(item.segment, contributes: { $0.contributeSubject(item.segment, item.subject) })
        }
        for (scope, listSegment) in lists {
          Scope(listSegment, bindings: bindings(at: scope, for: target)) {
            for item in items where listScope(of: item.segment) == scope {
              Scope(item.segment, contributes: { $0.contributeSubject(item.segment, item.subject) })
            }
          }
        }
      }
    }
    let path = FocusPath.root(segment)
    system.focus(path)
    return Fixture(target: target, system: system, path: path)
  }

  /// Tells if the command of `verb` is available in `fixture`.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - fixture: The fixture.
  /// - Returns: `true` when the command is available.
  static func isAvailable(_ verb: AgentCommandVerb, in fixture: Fixture) throws -> Bool {
    let definition = try #require(fixture.system.registry.definition(for: verb.id, at: fixture.path))
    return definition.make(nil).availability(in: fixture.system.context()).isAvailable
  }

  /// Sends a user message and an agent message from the agent for each of
  /// ``turnCount`` turns, and waits until the model holds each entry.
  ///
  /// - Parameter session: The scripted session.
  /// - Returns: The row key of each user message entry, in order.
  /// - Throws: The error of the transport.
  static func sendTurns(to session: ScriptedSession) async throws -> [String] {
    for turn in 0..<turnCount {
      try await session.sendUpdate(
        WireBlockJSON.makeChunk(
          "user_message_chunk", messageID: "turn-\(turn)", block: WireBlockJSON.makeText("Question \(turn).")))
      try await session.sendUpdate(
        WireBlockJSON.makeChunk(
          "agent_message_chunk", messageID: "answer-\(turn)", block: WireBlockJSON.makeText("Answer \(turn).")))
    }
    let model = session.model
    await ObservationWait.until { model.transcript.count == 2 * turnCount }
    return model.transcript.compactMap { entry in
      if case .userMessage = entry { entry.rowKey } else { nil }
    }
  }

  // MARK: - Registration

  @Test func theScopeListsEachCommandOfTheKit() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let fixture = Self.makeFixture(session: session.model) { $0.forkFromHere = Self.forkAction }

    let ids = Set(fixture.system.registry.definitions(at: fixture.path).map(\.id))

    #expect(ids.count == Self.verbCount)
    #expect(ids == Set(AgentCommandVerb.allCases.map(\.id)))
  }

  @Test func eachVerbHasATitleAndAnIdThatMapsBack() {
    CommandTestSupport.expectKitPrefix(of: AgentCommandVerb.allCases, id: \.id)
    for verb in AgentCommandVerb.allCases {
      #expect(!verb.title.isEmpty)
      #expect(AgentCommandVerb(id: verb.id) == verb)
    }
    #expect(AgentCommandVerb(id: "editor.copy") == nil)
  }

  @Test func theDefinitionsCarryTheDefaultKeys() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let fixture = Self.makeFixture(session: session.model)

    let cancel = fixture.system.registry.definition(for: AgentCommandVerb.cancel.id, at: fixture.path)
    let focus = fixture.system.registry.definition(
      for: AgentCommandVerb.focusComposer.id, at: fixture.path)

    #expect(cancel?.keys[.cua] == StandardChords.stop)
    #expect(focus?.keys.isEmpty == true)
  }

  @Test func theKeyOfThePresentationIsTheFirstDefaultKey() {
    #expect(AgentCommandVerb.cancel.presentation.key == StandardChords.stop)
  }

  /// Return and Command-Return are keys of the composer, not of the thread:
  /// Send Message is the default action of the composer, and Send Now has
  /// Command-Return there (``ComposerCommandRegistration``).
  ///
  /// A production change that fails this test: the thread scope gives
  /// Command-Return to Send Message again.
  @Test(arguments: [AgentCommandVerb.send, .sendNow])
  func aSendVerbHasNoKeyAtTheThreadScope(_ verb: AgentCommandVerb) {
    #expect(verb.presentation.key == nil)
  }

  @Test func aVerbWithNoDefaultKeyHasAPresentationWithNoKey() {
    #expect(AgentCommandVerb.focusComposer.presentation.key == nil)
  }

  @Test(arguments: AgentCommandVerb.allCases)
  func thePresentationHasTheIdAndTheTitleOfTheVerb(_ verb: AgentCommandVerb) {
    let presentation = verb.presentation

    #expect(presentation.id == verb.id)
    #expect(presentation.title == verb.title)
  }

  @Test(arguments: AgentCommandVerb.allCases)
  func thePresentationHasTheIconAndThePlacesOfTheVerb(_ verb: AgentCommandVerb) {
    let presentation = verb.presentation

    #expect(presentation.icon == verb.icon)
    #expect(presentation.menu == verb.menu)
    #expect(presentation.contextMenu == verb.contextMenu)
  }

  @Test func aSecondRegistrationDoesNotAddTheKeysAgain() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let target = AgentCommandTarget()
    target.session = session.model
    let path = FocusPath.root(AgentCommandTarget.segment(for: session.model))
    var registry = CommandRegistry()

    AgentCommandRegistration.register(target, at: path, into: &registry)
    AgentCommandRegistration.register(target, at: path, into: &registry)

    let bindings = registry.keymapStack(for: .cua, at: path).bindings(for: KeySequence(.escape))
    let actions = bindings.map(\.action)
    let escapeVerbs: [AgentCommandVerb] = [.clearSearchHits, .cancel]
    #expect(actions == escapeVerbs.map { .command($0.id) })
    #expect(registry.tree.nodes.filter { $0.path == path }.count == 1)

    AgentCommandRegistration.deregister(at: path, from: &registry)
    #expect(registry.tree.nodes.isEmpty)
  }

  /// Two mounts of one session register at the same path through
  /// `CommandSystem.mount(at:by:register:)`, the newer one before the older
  /// one goes away, as ``AgentCommandMount`` does with its
  /// ``AgentScopeMount``. The unmount of the older mount keeps the commands
  /// of the newer mount, and the unmount of the last mount removes them at
  /// once.
  @Test func onlyTheLastMountOfAPathRemovesItsCommands() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let path = FocusPath.root(AgentCommandTarget.segment(for: session.model))
    let system = CommandSystem()
    let older = AgentScopeMount(unregister: AgentCommandRegistration.deregister(at:from:))
    let newer = AgentScopeMount(unregister: AgentCommandRegistration.deregister(at:from:))
    let olderTarget = AgentCommandTarget()
    olderTarget.session = session.model
    olderTarget.forkFromHere = Self.forkAction
    let newerTarget = AgentCommandTarget()
    newerTarget.session = session.model
    newerTarget.forkFromHere = Self.forkAction

    older.mount(at: path, in: system) { AgentCommandRegistration.register(olderTarget, at: path, into: &$0) }
    newer.mount(at: path, in: system) { AgentCommandRegistration.register(newerTarget, at: path, into: &$0) }

    older.unmount()
    #expect(system.registry.tree.nodes.contains { $0.path == path })
    #expect(system.registry.definitions(at: path).count == Self.verbCount)

    newer.unmount()
    #expect(!system.registry.tree.nodes.contains { $0.path == path })
    #expect(system.registry.definitions(at: path).isEmpty)
  }

  /// The deregistration of the last mount of a path removes each verb and
  /// each key of the verbs, the secondary chords too. Thus no surface that
  /// reads the whole registry still lists a command of the thread, and no
  /// definition keeps the target of the mount alive.
  @Test func theDeregistrationRemovesEachVerbAndItsKeys() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let target = AgentCommandTarget()
    target.session = session.model
    let path = FocusPath.root(AgentCommandTarget.segment(for: session.model))
    var registry = CommandRegistry()
    AgentCommandRegistration.register(target, at: path, into: &registry)

    AgentCommandRegistration.deregister(at: path, from: &registry)

    #expect(registry.definitions(at: path).isEmpty)
    for entry in AgentKeymap.bindings {
      let keymap = registry.keymapStack(for: entry.mode, at: entry.scope.path(inThreadAt: path))
      #expect(keymap.bindings(for: KeySequence(canonical: entry.chord.rawValue)).isEmpty, "\(entry.chord)")
    }
  }

  /// The `.commandScope` of the thread writes the `.scope` part of the node.
  /// The deregistration removes only the `.host` part that the registration
  /// wrote, so the node stays while the `.scope` part stays.
  @Test func theDeregistrationKeepsTheScopePartOfTheNode() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let target = AgentCommandTarget()
    target.session = session.model
    let path = FocusPath.root(AgentCommandTarget.segment(for: session.model))
    var registry = CommandRegistry()
    registry.tree = registry.tree.merging(nil, by: .scope, at: path)
    AgentCommandRegistration.register(target, at: path, into: &registry)

    AgentCommandRegistration.deregister(at: path, from: &registry)

    #expect(registry.tree.nodes.contains { $0.path == path })
    registry.tree = registry.tree.removing(.scope, at: path)
    #expect(registry.tree.nodes.isEmpty)
  }

  /// The `.commandScope` of the thread writes the subject as the `.scope`
  /// part of the node. The registration writes only its own part, so the
  /// fold has the subject while the scope part stays, and no copy of it after
  /// the scope part goes.
  @Test func theRegistrationKeepsNoCopyOfTheSubjectOfTheScope() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = session.model
    let target = AgentCommandTarget()
    target.session = model
    let segment = AgentCommandTarget.segment(for: model)
    let path = FocusPath.root(segment)
    var registry = CommandRegistry()
    registry.tree = registry.tree.merging({ $0.contributeSubject(segment, model) }, by: .scope, at: path)

    AgentCommandRegistration.register(target, at: path, into: &registry)
    #expect(registry.tree.fold(at: path).subject(for: segment) as? SessionModel === model)

    registry.tree = registry.tree.removing(.scope, at: path)
    #expect(registry.tree.fold(at: path).subject(for: segment) == nil)
  }

  // MARK: - Eligibility

  @Test func anUnavailableCommandTellsTheReason() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let fixture = Self.makeFixture(session: session.model)

    let explanation = AgentCommand(verb: .cancel, target: fixture.target, payload: nil)
      .availability(in: fixture.system.context())

    #expect(explanation == .unavailable(reason: AgentCommandTarget.reason(for: .cancel)))
  }

  @Test func aCommandWithNoTargetIsUnavailable() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let fixture = Self.makeFixture(session: session.model)

    let command = AgentCommand(verb: .copyThread, target: nil, payload: nil)

    #expect(!command.availability(in: fixture.system.context()).isAvailable)
    #expect(!command.run(in: fixture.system.context()))
  }

  @Test func theViewCommandsNeedTheirParts() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    _ = try await Self.sendTurns(to: session)
    let fixture = Self.makeFixture(session: session.model)

    #expect(try !Self.isAvailable(.jumpToNext, in: fixture))
    #expect(try !Self.isAvailable(.scrollToTop, in: fixture))
    #expect(try !Self.isAvailable(.scrollToBottom, in: fixture))
    #expect(try !Self.isAvailable(.toggleExpandAll, in: fixture))
    #expect(try !Self.isAvailable(.focusComposer, in: fixture))
    #expect(try !Self.isAvailable(.send, in: fixture))
    #expect(try Self.isAvailable(.copyThread, in: fixture))
  }

  // MARK: - Send and cancel

  @Test func sendWithBlankTextDoesNothing() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let fixture = Self.makeFixture(session: session.model)

    #expect(!fixture.system.perform(AgentCommandVerb.send.id, payload: AgentCommandPayload.text(" \n")))
  }

  @Test func sendWithNoPayloadSubmitsTheComposer() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let submits = CallCounter()
    let fixture = Self.makeFixture(session: session.model) { target in
      target.composer = AgentComposerHook(
        owner: ObjectIdentifier(target), canSubmit: { true }, submit: {
          submits.count += 1
          return nil
        },
        load: { _ in }, focus: { true })
    }

    #expect(fixture.system.perform(AgentCommandVerb.send.id))
    #expect(submits.count == 1)
  }

  /// The session is a preview model that the test builds from values, with
  /// no wire. `apply(_:)` folds the `running` state at once, and the request
  /// sender records the notification that the cancel sends.
  @Test func dispatchingCancelSendsSessionCancel() async throws {
    let sender = PreviewSessionRequestSender()
    let model = SessionModel.preview(requestSender: sender)
    let starts = ReportRecorder<String>()
    let fixture = Self.makeFixture(session: model) { $0.requestStartReport = starts.report }
    model.apply(.stateUpdate(.running(RunningStateUpdate())))

    try #require(fixture.system.perform(AgentCommandVerb.cancel.id))
    // The command starts the cancel in the same step as the dispatch, so a
    // dispatch that started nothing stops the test here.
    try #require(starts.values == [ScriptedSession.cancelMethod])
    await ObservationWait.until { !sender.sent.isEmpty }
    #expect(sender.sent == [.cancel(CancelSessionNotification(sessionId: model.sessionId))])
  }

  // MARK: - Keymap

  @Test func escapeResolvesToCancelWhileRunning() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let fixture = Self.makeFixture(session: session.model)
    let escape = KeySequence(.escape)

    #expect(fixture.system.registry.resolveKey(escape, mode: .cua, at: fixture.path) == .unbound)

    try await Self.sendState(ScriptedSession.runningState, to: session)
    #expect(
      fixture.system.registry.resolveKey(escape, mode: .cua, at: fixture.path)
        == .command(AgentCommandVerb.cancel.id, scope: fixture.path))
  }

  /// The thread scope binds the chords of the Mac keys of the thread verbs,
  /// in the order of the bindings: Esc offers Clear Search Hits before Stop,
  /// as the scope does.
  ///
  /// A production change that fails this test: a thread verb has another
  /// key, or Esc offers Stop first.
  @Test func theThreadScopeBindsTheMacKeysOfEachThreadVerb() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let target = AgentCommandTarget()
    target.session = session.model
    let path = FocusPath.root(AgentCommandTarget.segment(for: session.model))
    var registry = CommandRegistry()
    AgentCommandRegistration.register(target, at: path, into: &registry)
    let expected: [(KeyChord, [AgentCommandVerb])] = [
      ("⌘↩", []), ("⌘.", [.cancel]), ("⎋", [.clearSearchHits, .cancel]),
      ("⇧⌘O", [.jumpToSession]), ("⌘G", [.findNextHit]), ("⇧⌘G", [.findPreviousHit]),
      (StandardChords.expandAll, [.toggleExpandAll]),
    ]

    let keymap = registry.keymapStack(for: .cua, at: path)
    let actions = expected.map { chord, _ in keymap.bindings(for: chord.asSequence).map(\.action) }

    #expect(actions == expected.map { _, verbs in verbs.map { .command($0.id) } })
  }

  /// Each Mac key of a thread verb is a chord of the shared EditorKit table
  /// (D137), so the agent keys and the board keys never disagree.
  @Test func theMacKeysAreTheStandardChords() {
    let expected: [AgentCommandVerb: [KeyChord]] = [
      .cancel: [StandardChords.stop, StandardChords.leave],
      .clearSearchHits: [StandardChords.leave],
      .toggleExpandAll: [StandardChords.expandAll],
    ]

    for (verb, chords) in expected {
      #expect(AgentKeymap.defaultChords[verb] == chords, "\(verb)")
    }
  }

  // MARK: - Permission

  @Test func approveSelectsTheAllowOnceOptionOfTheFirstRequest() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let starts = ReportRecorder<String>()
    let fixture = Self.makeFixture(session: session.model) { $0.requestStartReport = starts.report }
    _ = try await session.receivePermissionRequest(id: AgentCommandFixtures.agentRequestID)

    try #require(fixture.system.perform(AgentCommandVerb.approvePending.id))
    // The command starts the answer in the same step as the dispatch, so a
    // dispatch that started nothing stops the test here.
    try #require(starts.values == [ScriptedSession.permissionMethod])
    let result = await session.result(ofRequest: AgentCommandFixtures.agentRequestID)

    #expect(result?["outcome"]?["optionId"]?.stringValue == AgentCommandFixtures.allowOptionID)
  }

  @Test func rejectAnswersTheRequestOfThePayloadAndSendsTheComment() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = session.model
    let starts = ReportRecorder<String>()
    let fixture = Self.makeFixture(session: model) { $0.requestStartReport = starts.report }
    _ = try await session.receivePermissionRequest(id: AgentCommandFixtures.agentRequestID)
    try await session.sendRequest(
      ScriptedSession.permissionMethod, id: Self.secondRequestID, params: ScriptedSession.permissionParams)
    await ObservationWait.until { model.pendingPermissions.count == 2 }
    let second = try #require(model.pendingPermissions.last)
    let payload = AgentCommandPayload.permission(
      request: second.id, option: PermissionOptionId(rawValue: AgentCommandFixtures.rejectOptionID),
      comment: Self.comment)

    try #require(fixture.system.perform(AgentCommandVerb.rejectPending.id, payload: payload))
    // The command starts the answer in the same step as the dispatch, so a
    // dispatch that started nothing stops the test here.
    try #require(starts.values == [ScriptedSession.permissionMethod])
    let result = await session.result(ofRequest: Self.secondRequestID)
    await ObservationWait.until { !session.promptTexts.isEmpty }

    #expect(result?["outcome"]?["optionId"]?.stringValue == AgentCommandFixtures.rejectOptionID)
    #expect(model.pendingPermissions.count == 1)
    #expect(session.promptTexts == [Self.comment])
  }

  /// Sends two permission requests from the agent, and waits until the
  /// session model holds both.
  ///
  /// - Parameter session: The scripted session.
  /// - Returns: The two pending requests, oldest first.
  /// - Throws: The error of the transport.
  static func receiveTwoPermissionRequests(
    in session: ScriptedSession
  ) async throws -> (first: PendingPermissionRequest, second: PendingPermissionRequest) {
    let model = session.model
    let first = try await session.receivePermissionRequest(id: AgentCommandFixtures.agentRequestID)
    try await session.sendRequest(
      ScriptedSession.permissionMethod, id: secondRequestID, params: ScriptedSession.permissionParams)
    await ObservationWait.until { model.pendingPermissions.count == 2 }
    return (first, try #require(model.pendingPermissions.last))
  }

  @Test func approveAnswersTheFrontRequestWhenItIsAPermission() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = session.model
    let starts = ReportRecorder<String>()
    let fixture = Self.makeFixture(session: model) { $0.requestStartReport = starts.report }
    let requests = try await Self.receiveTwoPermissionRequests(in: session)
    model.bringToFront(requests.second.id)

    try #require(fixture.system.perform(AgentCommandVerb.approvePending.id))
    // The command starts the answer in the same step as the dispatch, so a
    // dispatch that started nothing stops the test here.
    try #require(starts.values == [ScriptedSession.permissionMethod])
    let result = await session.result(ofRequest: Self.secondRequestID)

    #expect(result?["outcome"]?["optionId"]?.stringValue == AgentCommandFixtures.allowOptionID)
    #expect(model.pendingPermissions.map(\.id) == [requests.first.id])
  }

  @Test func previousAndNextMoveTheFrontOfTheSessionAndStopAtTheEnds() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = session.model
    let fixture = Self.makeFixture(session: model)
    #expect(try !Self.isAvailable(.previousRequest, in: fixture))
    #expect(try !Self.isAvailable(.nextRequest, in: fixture))

    let requests = try await Self.receiveTwoPermissionRequests(in: session)
    #expect(try !Self.isAvailable(.previousRequest, in: fixture))
    #expect(fixture.system.perform(AgentCommandVerb.nextRequest.id))
    #expect(model.frontRequest?.id == requests.second.id)
    #expect(try !Self.isAvailable(.nextRequest, in: fixture))

    #expect(fixture.system.perform(AgentCommandVerb.previousRequest.id))
    #expect(model.frontRequest?.id == requests.first.id)
  }

  @Test func previousAndNextAreNotAvailableWithOneRequest() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let fixture = Self.makeFixture(session: session.model)
    _ = try await session.receivePermissionRequest(id: AgentCommandFixtures.agentRequestID)

    #expect(try !Self.isAvailable(.previousRequest, in: fixture))
    #expect(try !Self.isAvailable(.nextRequest, in: fixture))
  }

  @Test func theAnswerCommandsNeedAMatchingOption() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = session.model
    let fixture = Self.makeFixture(session: model)
    let request = try await session.receivePermissionRequest(id: AgentCommandFixtures.agentRequestID)
    let allow = PermissionOptionId(rawValue: AgentCommandFixtures.allowOptionID)
    let wrongKind = AgentCommandPayload.permission(request: request.id, option: allow)

    #expect(!fixture.system.perform(AgentCommandVerb.rejectPending.id, payload: wrongKind))
    #expect(model.pendingPermissions.count == 1)
  }

  // MARK: - Thread view commands

  @Test func copyThreadCopiesTheMessagesAsPlainText() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = session.model
    try await NSPasteboard.withIsolatedAsync { pasteboard in
      let fixture = Self.makeFixture(session: model) { $0.pasteboard = pasteboard }
      #expect(AgentCommandTarget.plainText(of: model).isEmpty)
      try await session.sendUpdate(
        WireBlockJSON.makeChunk("user_message_chunk", messageID: "copy-u", block: WireBlockJSON.makeText("Hi.")))
      try await session.sendUpdate(
        WireBlockJSON.makeToolCallUpdate(id: "copy-c", fields: #""title": "Read", "kind": "read", "status": "completed""#))
      try await session.sendUpdate(
        WireBlockJSON.makeChunk("agent_message_chunk", messageID: "copy-m", block: WireBlockJSON.makeText("Hello.")))
      await ObservationWait.until { model.transcript.count == 3 }

      #expect(fixture.system.perform(AgentCommandVerb.copyThread.id))
      #expect(pasteboard.string(forType: .string) == "User:\nHi.\n\nAssistant:\nHello.")
    }
  }

  /// The manager sends the scroll to the bottom from a main-actor task, so
  /// the scroll target comes after the command returns. The observable
  /// recorder of the targets is the event that the task ran.
  @Test func scrollToBottomPinsTheList() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let userKeys = try await Self.sendTurns(to: session)
    let targets = ReportRecorder<ScrollAnchorTarget>()
    let anchors = ScrollAnchorManager { targets.report($0) }
    anchors.noteLastItemChanged(to: session.model.transcript.last?.rowKey)
    anchors.noteVisible(ids: [try #require(userKeys.first)], distanceFromBottom: .greatestFiniteMagnitude)
    let fixture = Self.makeFixture(session: session.model) { $0.anchors = anchors }
    let targetsBefore = targets.values.count

    try #require(fixture.system.perform(AgentCommandVerb.scrollToBottom.id))
    try #require(anchors.isPinnedToBottom)
    await ObservationWait.until { targets.values.count > targetsBefore }
    #expect(Array(targets.values.dropFirst(targetsBefore)) == [.bottom])
  }

  @Test func theJumpCommandsGoToTheNextAndThePreviousTurn() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let userKeys = try await Self.sendTurns(to: session)
    try #require(userKeys.count == Self.turnCount)
    let keys = session.model.transcript.map(\.rowKey)
    var targets: [ScrollAnchorTarget] = []
    let anchors = ScrollAnchorManager { targets.append($0) }
    let fixture = Self.makeFixture(session: session.model) { $0.anchors = anchors }

    #expect(try !Self.isAvailable(.jumpToPrevious, in: fixture))
    #expect(fixture.system.perform(AgentCommandVerb.jumpToNext.id))
    #expect(targets == [.item(userKeys[0])])
    // The list reports the rows of the jump. Until this report, the manager
    // keeps the jump item as the visible item.
    anchors.noteVisible(ids: [keys[0], keys[1]], distanceFromBottom: .greatestFiniteMagnitude)

    // The answer of the second turn and the user message of the third turn.
    anchors.noteVisible(ids: [keys[3], userKeys[2]], distanceFromBottom: .greatestFiniteMagnitude)
    #expect(fixture.system.perform(AgentCommandVerb.jumpToNext.id))
    #expect(fixture.system.perform(AgentCommandVerb.jumpToPrevious.id))
    #expect(targets == [.item(userKeys[0]), .item(userKeys[2]), .item(userKeys[1])])
    #expect(anchors.anchorID == userKeys[1])

    // The user scrolls to the bottom. Until a scroll of the user, the
    // manager keeps the jump item as the visible item.
    anchors.noteScrollByUser()
    anchors.noteVisible(ids: [userKeys[2]], distanceFromBottom: 0)
    #expect(try !Self.isAvailable(.jumpToNext, in: fixture))
  }

  @Test func focusComposerCallsTheFocusOfTheComposer() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let focuses = CallCounter()
    let fixture = Self.makeFixture(session: session.model) { target in
      target.composer = AgentComposerHook(
        owner: ObjectIdentifier(target), canSubmit: { false }, submit: { nil }, load: { _ in },
        focus: {
          focuses.count += 1
          return true
        })
    }

    #expect(fixture.system.perform(AgentCommandVerb.focusComposer.id))
    #expect(focuses.count == 1)

    fixture.target.removeComposer(owner: ObjectIdentifier(focuses))
    #expect(fixture.target.composer != nil)
    fixture.target.removeComposer(owner: ObjectIdentifier(fixture.target))
    #expect(fixture.target.composer == nil)
  }

  // MARK: - Session model

  /// Sends a `state_update` from the agent, and waits until the agent state
  /// of the session model changes.
  ///
  /// The update must differ from the agent state of the model, so that its
  /// fold is certain to change the state.
  ///
  /// - Parameters:
  ///   - update: The JSON text of the update, such as
  ///     ``ScriptedSession/runningState``.
  ///   - session: The scripted session.
  /// - Throws: The error of the transport.
  static func sendState(_ update: String, to session: ScriptedSession) async throws {
    let model = session.model
    let before = model.agentState
    try await session.sendUpdate(update)
    await ObservationWait.until { model.agentState != before }
  }

  @Test func cancelFollowsTheAgentStateOfTheSessionModel() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let fixture = Self.makeFixture(session: session.model)

    #expect(try !Self.isAvailable(.cancel, in: fixture))

    try await Self.sendState(ScriptedSession.runningState, to: session)
    #expect(try Self.isAvailable(.cancel, in: fixture))

    try await Self.sendState(ScriptedSession.requiresActionState, to: session)
    #expect(try Self.isAvailable(.cancel, in: fixture))

    try await Self.sendState(ScriptedSession.idleState, to: session)
    #expect(try !Self.isAvailable(.cancel, in: fixture))
  }

  @Test func theAnswerCommandsFollowThePendingPermissionsOfTheSessionModel() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = session.model
    let starts = ReportRecorder<String>()
    let fixture = Self.makeFixture(session: model) { $0.requestStartReport = starts.report }

    #expect(try !Self.isAvailable(.approvePending, in: fixture))
    #expect(try !Self.isAvailable(.rejectPending, in: fixture))

    _ = try await session.receivePermissionRequest(id: AgentCommandFixtures.agentRequestID)
    #expect(try Self.isAvailable(.approvePending, in: fixture))
    #expect(try Self.isAvailable(.rejectPending, in: fixture))

    try #require(fixture.system.perform(AgentCommandVerb.rejectPending.id))
    // The command starts the answer in the same step as the dispatch, so a
    // dispatch that started nothing stops the test here.
    try #require(starts.values == [ScriptedSession.permissionMethod])
    let result = await session.result(ofRequest: AgentCommandFixtures.agentRequestID)

    #expect(result?["outcome"]?["optionId"]?.stringValue == AgentCommandFixtures.rejectOptionID)
    #expect(model.pendingPermissions.isEmpty)
    #expect(try !Self.isAvailable(.approvePending, in: fixture))
    #expect(try !Self.isAvailable(.rejectPending, in: fixture))
  }

  @Test func sendWithATextPayloadSendsAPromptOfTheSessionModel() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let starts = ReportRecorder<String>()
    let fixture = Self.makeFixture(session: session.model) { $0.requestStartReport = starts.report }

    try #require(fixture.system.perform(AgentCommandVerb.send.id, payload: AgentCommandPayload.text(Self.message)))
    // The command starts the prompt in the same step as the dispatch, so a
    // dispatch that started nothing stops the test here.
    try #require(starts.values == [ScriptedSession.promptMethod])
    let agent = session.agent
    await ObservationWait.until { !agent.messages(method: ScriptedSession.promptMethod).isEmpty }

    #expect(session.promptTexts == [Self.message])
  }

  /// The agent sends the chunks in order, and the model folds them in
  /// order. The last chunk is only for the assistant, so the plain text does
  /// not change with it; the wait is for the agent message entry to hold the
  /// three blocks.
  @Test func theCopyTextOfASessionJoinsTheChunksAndOmitsBlocksThatAreNotForTheUser() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = session.model
    let expected = "User:\nHi.\n\nAssistant:\nHello."
    let blocks = [WireBlockJSON.makeText("Hel"), WireBlockJSON.makeText("lo."), Self.assistantOnlyText]

    try await session.sendUpdate(
      WireBlockJSON.makeChunk("user_message_chunk", messageID: "copy-u", block: WireBlockJSON.makeText("Hi.")))
    for block in blocks {
      try await session.sendUpdate(WireBlockJSON.makeChunk("agent_message_chunk", messageID: "copy-m", block: block))
    }
    await ObservationWait.until {
      AgentMessageLookup.agentMessage(messageID: "copy-m", in: model)?.content.count == blocks.count
    }

    #expect(AgentCommandTarget.plainText(of: model) == expected)
  }

  @Test func toggleExpandAllExpandsEachEntryOfTheSessionModelThenCollapsesEachEntry() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = session.model
    let store = ExpandedBlocksStore()
    let fixture = Self.makeFixture(session: model) { $0.expandedBlocks = store }

    #expect(try !Self.isAvailable(.toggleExpandAll, in: fixture))
    try await session.sendUpdate(
      WireBlockJSON.makeChunk("user_message_chunk", messageID: "expand-u", block: WireBlockJSON.makeText("Hi.")))
    try await session.sendUpdate(
      WireBlockJSON.makeChunk("agent_message_chunk", messageID: "expand-m", block: WireBlockJSON.makeText("Hello.")))
    await ObservationWait.until { model.transcript.count == 2 }

    #expect(fixture.system.perform(AgentCommandVerb.toggleExpandAll.id))
    #expect(model.transcript.allSatisfy { store.isExpanded(entry: $0) })

    #expect(fixture.system.perform(AgentCommandVerb.toggleExpandAll.id))
    #expect(model.transcript.allSatisfy { !store.isExpanded(entry: $0) })
  }

  @Test func toggleExpandAllCollapsesTheEntriesThatThePolicyExpands() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = session.model
    let store = ExpandedBlocksStore { _ in true }
    let fixture = Self.makeFixture(session: model) { $0.expandedBlocks = store }
    try await session.sendUpdate(
      WireBlockJSON.makeChunk("agent_message_chunk", messageID: "policy-m", block: WireBlockJSON.makeText("Hello.")))
    await ObservationWait.until { !model.transcript.isEmpty }
    #expect(model.transcript.allSatisfy { store.isExpanded(entry: $0) })

    #expect(fixture.system.perform(AgentCommandVerb.toggleExpandAll.id))

    #expect(model.transcript.allSatisfy { !store.isExpanded(entry: $0) })
  }
}
