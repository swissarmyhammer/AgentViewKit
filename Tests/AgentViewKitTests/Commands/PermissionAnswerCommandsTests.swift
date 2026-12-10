@testable import AgentViewKit
import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsTestSupport
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient
import Testing

/// Tests of the answer commands of a permission request, each run with no
/// key and no button (D259, cards ^rg5d8st and ^y9b0k3f).
///
/// The session scope registers Approve Request (`agent.approvePending`),
/// Approve Always (`agent.approveAlways`), Reject Request
/// (`agent.rejectPending`), Reject Always (`agent.rejectAlways`) and Approve
/// and Switch to Auto Mode (`agent.approveAndSwitchToAuto`). Each answer
/// command selects the option of its own kind, whatever the order of the
/// card is. In the scope of an option button (`agentPermissionOption:<id>`),
/// the command selects the option of that scope, and its button shows the
/// name of that option.
@MainActor struct PermissionAnswerCommandsTests {
  /// The method of a set-config-option request.
  static let setConfigOptionMethod = "session/set_config_option"

  /// The kind of an option that no ACP kind has, as a source-defined option
  /// sends.
  static let folderKind = PermissionOptionKind.unknown("folder")

  /// The `mode` config option of a session in the `ask` mode, with an `auto`
  /// choice.
  static let askModeOption = #"""
    {"configId": "mode", "name": "Mode", "category": "mode", "type": "select",
     "currentValue": "ask",
     "options": [{"value": "ask", "name": "Ask"}, {"value": "auto", "name": "Auto"}]}
    """#

  /// The params of a permission request with an option of each kind in
  /// `kinds`. Each option has the wire value of its kind as its id, and the
  /// name `Name of <wire value>`.
  ///
  /// - Parameter kinds: The kinds of the options, in request order.
  /// - Returns: The JSON text of the params.
  static func makeParams(
    kinds: [PermissionOptionKind] = [.allowOnce, .allowAlways, .rejectOnce, .rejectAlways]
  ) -> String {
    let options = kinds.map { kind in
      #"{"optionId": "\#(kind.wireValue)", "name": "\#(name(of: kind))", "kind": "\#(kind.wireValue)"}"#
    }
    return #"""
      {"sessionId": "\#(ScriptedSession.sessionID)", "title": "Run the tool?",
       "options": [\#(options.joined(separator: ","))]}
      """#
  }

  /// The name of the option of `kind` in ``makeParams(kinds:)``.
  ///
  /// - Parameter kind: The kind of the option.
  /// - Returns: The name.
  static func name(of kind: PermissionOptionKind) -> String {
    "Name of \(kind.wireValue)"
  }

  /// Opens a scripted session whose `session/new` result has the `mode`
  /// option ``askModeOption``.
  ///
  /// - Returns: The session.
  /// - Throws: The error of `initialize` or of `session/new`.
  static func openSessionInAskMode() async throws -> ScriptedSession {
    try await ScriptedSession.open { agent in
      agent.results["session/new"] =
        #"{"sessionId": "\#(ScriptedSession.sessionID)", "configOptions": [\#(askModeOption)]}"#
    }
  }

  /// Runs `verb` with no key and no payload at the scope of the session, and
  /// gives the id of the option that the agent receives.
  ///
  /// - Parameters:
  ///   - verb: The answer verb.
  ///   - kinds: The kinds of the options of the request.
  /// - Returns: The `optionId` of the result of the request.
  /// - Throws: An issue when the command does not run.
  static func selectedOption(
    by verb: AgentCommandVerb, kinds: [PermissionOptionKind] = [.allowOnce, .allowAlways, .rejectOnce, .rejectAlways]
  ) async throws -> String? {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let starts = ReportRecorder<String>()
    let fixture = AgentCommandsTests.makeFixture(session: session.model) { $0.requestStartReport = starts.report }
    _ = try await session.receivePermissionRequest(
      id: AgentCommandFixtures.agentRequestID, params: makeParams(kinds: kinds))

    try #require(fixture.system.perform(verb.id))
    // The command starts the answer in the same step as the dispatch, so a
    // dispatch that started nothing stops the test here.
    try #require(starts.values == [ScriptedSession.permissionMethod])
    let result = await session.result(ofRequest: AgentCommandFixtures.agentRequestID)
    return result?["outcome"]?["optionId"]?.stringValue
  }

  /// A harness with the scope of the session, the scope of the card of
  /// `request`, and the scope of the button of `option` in it.
  ///
  /// - Parameters:
  ///   - session: The session model.
  ///   - request: The pending request of the card.
  ///   - option: The option of the button.
  /// - Returns: The harness, focused at the scope of the button, and the
  ///   target.
  static func optionScopeHarness(
    session: SessionModel, request: PendingPermissionRequest, option: FoundationModelsACP.PermissionOption
  ) -> (system: CommandSystemHarness, target: AgentCommandTarget) {
    let target = AgentCommandTarget()
    target.session = session
    let thread = AgentCommandTarget.segment(for: session)
    let card = AgentScopeKind.request(request.id)
    let button = AgentScopeKind.permissionOption(option.optionId)
    let choice = PermissionOptionChoice(option)
    let system = CommandSystemHarness {
      Scope(thread, bindings: AgentCommandsTests.bindings(at: .thread, for: target)) {
        Scope(card, contributes: { $0.contributeSubject(card, request) }) {
          Scope(button, contributes: { $0.permissionOption = choice })
        }
      }
    }
    system.focus(FocusPath.root(thread).appending(card).appending(button))
    return (system, target)
  }

  // MARK: - Each answer selects the option of its kind

  /// A production change that fails this test: Approve Request selects the
  /// first allow option of the Mac order, which is the kept answer.
  @Test func approveRequestSelectsTheAllowOnceOption() async throws {
    #expect(try await Self.selectedOption(by: .approvePending) == PermissionOptionKind.allowOnce.wireValue)
  }

  /// A production change that fails this test: Approve Always is no command.
  @Test func approveAlwaysSelectsTheAllowAlwaysOption() async throws {
    #expect(try await Self.selectedOption(by: .approveAlways) == PermissionOptionKind.allowAlways.wireValue)
  }

  /// A production change that fails this test: Reject Request selects the
  /// first reject option of the Mac order, which is the kept answer.
  @Test func rejectRequestSelectsTheRejectOnceOption() async throws {
    #expect(try await Self.selectedOption(by: .rejectPending) == PermissionOptionKind.rejectOnce.wireValue)
  }

  /// A production change that fails this test: Reject Always is no command.
  @Test func rejectAlwaysSelectsTheRejectAlwaysOption() async throws {
    #expect(try await Self.selectedOption(by: .rejectAlways) == PermissionOptionKind.rejectAlways.wireValue)
  }

  /// A production change that fails this test: Approve Always falls back to
  /// another allow option, so it answers "allow once" for a request with no
  /// kept answer.
  @Test func approveAlwaysIsNotAvailableWithNoAllowAlwaysOption() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let fixture = AgentCommandsTests.makeFixture(session: session.model)
    _ = try await session.receivePermissionRequest(
      id: AgentCommandFixtures.agentRequestID, params: Self.makeParams(kinds: [.allowOnce, .rejectOnce]))

    #expect(try !AgentCommandsTests.isAvailable(.approveAlways, in: fixture))
    #expect(try !AgentCommandsTests.isAvailable(.rejectAlways, in: fixture))
  }

  // MARK: - The scope of an option button

  /// A production change that fails this test: the command of an option
  /// button reads no option from the scope of the button, so the button of
  /// an unknown kind selects the allow-once option.
  @Test func approveRequestSelectsTheOptionOfTheButtonScope() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let request = try await session.receivePermissionRequest(
      id: AgentCommandFixtures.agentRequestID, params: Self.makeParams(kinds: [.allowOnce, Self.folderKind]))
    let folder = try #require(request.request.options.first { $0.kind == Self.folderKind })
    let harness = Self.optionScopeHarness(session: session.model, request: request, option: folder)

    try #require(harness.system.perform(AgentCommandVerb.approvePending.id))
    let result = await session.result(ofRequest: AgentCommandFixtures.agentRequestID)

    #expect(result?["outcome"]?["optionId"]?.stringValue == Self.folderKind.wireValue)
  }

  /// A production change that fails this test: each answer verb reads the
  /// option of the button scope, so Approve Request from the Session menu,
  /// while the Approve Always button has the focus, selects the kept answer.
  @Test func approveRequestInTheScopeOfAnotherButtonSelectsTheAllowOnceOption() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let request = try await session.receivePermissionRequest(
      id: AgentCommandFixtures.agentRequestID, params: Self.makeParams())
    let always = try #require(request.request.options.first { $0.kind == .allowAlways })
    let harness = Self.optionScopeHarness(session: session.model, request: request, option: always)

    try #require(harness.system.perform(AgentCommandVerb.approvePending.id))
    let result = await session.result(ofRequest: AgentCommandFixtures.agentRequestID)

    #expect(result?["outcome"]?["optionId"]?.stringValue == PermissionOptionKind.allowOnce.wireValue)
  }

  /// A production change that fails this test: the button of an answer
  /// command shows the kit title, and not the name that the agent gives the
  /// option of the button.
  @Test func theButtonTitleOfAnAnswerIsTheNameOfTheOptionOfTheScope() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let request = try await session.receivePermissionRequest(
      id: AgentCommandFixtures.agentRequestID, params: Self.makeParams())
    let always = try #require(request.request.options.first { $0.kind == .allowAlways })
    let harness = Self.optionScopeHarness(session: session.model, request: request, option: always)
    let path = try #require(harness.system.focused)
    let definition = try #require(
      harness.system.registry.definition(for: AgentCommandVerb.approveAlways.id, at: path))

    #expect(definition.buttonTitle?.resolve(in: harness.system.context()) == Self.name(of: .allowAlways))
  }

  // MARK: - Approve and Switch to Auto Mode

  /// A production change that fails this test: Approve and Switch to Auto
  /// Mode is no command, or it sets the mode before it answers.
  @Test func approveAndSwitchToAutoSelectsAllowOnceThenSetsTheMode() async throws {
    let session = try await Self.openSessionInAskMode()
    defer { session.close() }
    let starts = ReportRecorder<String>()
    let fixture = AgentCommandsTests.makeFixture(session: session.model) { $0.requestStartReport = starts.report }
    _ = try await session.receivePermissionRequest(
      id: AgentCommandFixtures.agentRequestID, params: Self.makeParams())

    try #require(fixture.system.perform(AgentCommandVerb.approveAndSwitchToAuto.id))
    // The command starts both requests in the same step as the dispatch.
    try #require(starts.values == [ScriptedSession.permissionMethod, Self.setConfigOptionMethod])
    let result = await session.result(ofRequest: AgentCommandFixtures.agentRequestID)

    #expect(result?["outcome"]?["optionId"]?.stringValue == PermissionOptionKind.allowOnce.wireValue)
  }

  /// A production change that fails this test: Approve and Switch to Auto
  /// Mode is available in a session with no auto mode.
  @Test func approveAndSwitchToAutoIsNotAvailableWithNoAutoMode() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let fixture = AgentCommandsTests.makeFixture(session: session.model)
    _ = try await session.receivePermissionRequest(
      id: AgentCommandFixtures.agentRequestID, params: Self.makeParams())

    #expect(try !AgentCommandsTests.isAvailable(.approveAndSwitchToAuto, in: fixture))
  }
}
