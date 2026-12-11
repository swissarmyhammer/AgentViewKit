import AgentViewKitDemoSupport
import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// Hosted tests of the buttons and the keys of a permission card in the
/// ``RequestDeck`` of a thread, in the agent command scope of its session
/// (D259, cards ^rg5d8st, ^a5z7k8t and ^y9b0k3f).
///
/// Each button of the card runs a command: a press, Space and the menus run
/// the same command. The card has no default action, so Return on the card
/// answers nothing. Each answer command reports the method of the request
/// that it starts (`\.requestStartReport`), in the same step as the press.
@Suite(.serialized, .hostedSerially) @MainActor struct PermissionCardCommandsHostedTests {
  /// The JSON-RPC id of the permission request of the agent.
  static let requestID = 100

  /// The method of a set-config-option request.
  static let setConfigOptionMethod = "session/set_config_option"

  /// The kinds of the options of the requests of the button tests: the four
  /// known kinds and a kind that no ACP option has.
  nonisolated static let kinds: [PermissionOptionKind] = [
    .allowOnce, .allowAlways, .rejectOnce, .rejectAlways, .unknown("folder"),
  ]

  /// Shows the thread and the deck of `session` in the agent command scope
  /// of the session, under `system` and the key router of the window.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - system: The command system of the window.
  ///   - starts: The report that gets the method of each request that a
  ///     command starts.
  ///   - groupsOff: The command groups that the host turns off.
  /// - Returns: The harness.
  static func mount(
    _ session: ScriptedSession, system: CommandSystem, starts: ObservationReport<String>,
    groupsOff: Set<AgentCommandGroup> = []
  ) -> HostedViewHarness<some View> {
    let harness = HostedViewHarness(size: AgentCommandScopeHostedTests.windowSize) {
      VStack {
        AgentThreadView(session: session.model, connection: session.connection)
        RequestDeck(session: session.model)
      }
      .accessibilityFocusScope()
      .agentCommandScope(session: session.model)
      .agentCommandGroups(off: groupsOff)
      .environment(\.sessionModel, session.model)
      .environment(\.requestStartReport, starts)
      .commandKeyRouting()
      .commandSystem(system)
      .transaction { $0.disablesAnimations = true }
    }
    harness.render()
    return harness
  }

  /// Gets a permission request with `params` from the agent and renders its
  /// card.
  ///
  /// - Parameters:
  ///   - params: The JSON text of the params of the request.
  ///   - session: The scripted session.
  ///   - harness: The harness that shows the deck.
  /// - Returns: The pending request.
  /// - Throws: The error of the transport.
  static func receive(
    _ params: String = PermissionViewHostedTests.makeParams(), in session: ScriptedSession,
    rendering harness: HostedViewHarness<some View>
  ) async throws -> PendingPermissionRequest {
    let pending = try await session.receivePermissionRequest(id: requestID, params: params)
    harness.render()
    return pending
  }

  // MARK: - The option buttons

  /// A production change that fails this test: the button of an option calls
  /// the session model itself, and runs no answer command, or the command
  /// selects another option than the option of the button.
  @Test(arguments: kinds)
  func eachOptionButtonRunsTheAnswerOfItsOption(kind: PermissionOptionKind) async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let starts = ReportRecorder<String>()
    let harness = Self.mount(session, system: CommandSystem(), starts: starts.report)
    defer { harness.close() }
    _ = try await Self.receive(PermissionViewHostedTests.makeParams(kinds: Self.kinds), in: session, rendering: harness)

    try PermissionViewHostedTests.press(kind, in: harness)
    // The command starts the answer in the same step as the press, so a
    // press that ran no command stops the test here.
    try #require(starts.values == [ScriptedSession.permissionMethod])
    let result = await session.result(ofRequest: Self.requestID)

    #expect(result == (try PermissionViewHostedTests.selectedResult(kind)))
    #expect(PermissionViewHostedTests.promptTexts(session).isEmpty)
  }

  /// A production change that fails this test: the card registers no answer
  /// command of its own, so with `control` off its buttons are gone and the
  /// request waits with no way out.
  @Test(arguments: kinds)
  func withControlOffEachOptionButtonShowsAndAnswers(kind: PermissionOptionKind) async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let starts = ReportRecorder<String>()
    let harness = Self.mount(session, system: CommandSystem(), starts: starts.report, groupsOff: [.control])
    defer { harness.close() }
    _ = try await Self.receive(PermissionViewHostedTests.makeParams(kinds: Self.kinds), in: session, rendering: harness)
    let identifier = PermissionView.optionIdentifier(for: PermissionViewHostedTests.optionID(kind))
    try #require(harness.element(identifier: identifier)?.label == kind.wireValue)

    try harness.perform(.press, on: identifier)
    try #require(starts.values == [ScriptedSession.permissionMethod])
    let result = await session.result(ofRequest: Self.requestID)

    #expect(result == (try PermissionViewHostedTests.selectedResult(kind)))
  }

  /// A production change that fails this test: with `control` off, the
  /// Reject with Comment… button is gone.
  @Test func withControlOffRejectWithCommentShows() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let harness = Self.mount(
      session, system: CommandSystem(), starts: ReportRecorder<String>().report, groupsOff: [.control])
    defer { harness.close() }
    _ = try await Self.receive(in: session, rendering: harness)

    harness.expectButton(identifier: PermissionView.rejectWithCommentIdentifier, label: "Reject with Comment…")
  }

  /// A production change that fails this test: the button of an answer
  /// command shows the title of the command, and not the name that the agent
  /// gives the option.
  @Test func eachOptionButtonShowsTheNameOfItsOption() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let harness = Self.mount(session, system: CommandSystem(), starts: ReportRecorder<String>().report)
    defer { harness.close() }
    _ = try await Self.receive(PermissionViewHostedTests.makeParams(kinds: Self.kinds), in: session, rendering: harness)

    for kind in Self.kinds {
      let button = harness.element(
        identifier: PermissionView.optionIdentifier(for: PermissionViewHostedTests.optionID(kind)))
      #expect(button?.label == kind.wireValue, "\(kind)")
    }
  }

  /// A production change that fails this test: in the scope of the card,
  /// the buttons are not in the Mac order (D259).
  @Test func theButtonsAreInTheMacOrder() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let harness = Self.mount(session, system: CommandSystem(), starts: ReportRecorder<String>().report)
    defer { harness.close() }
    _ = try await Self.receive(in: session, rendering: harness)

    let identifiers = harness.accessibilityElements().compactMap(\.identifier).filter {
      $0.hasPrefix(PermissionView.optionIdentifierPrefix) || $0 == PermissionView.rejectWithCommentIdentifier
    }

    #expect(
      identifiers == [
        PermissionView.optionIdentifier(for: PermissionViewHostedTests.optionID(.rejectAlways)),
        PermissionView.rejectWithCommentIdentifier,
        PermissionView.optionIdentifier(for: PermissionViewHostedTests.optionID(.rejectOnce)),
        PermissionView.optionIdentifier(for: PermissionViewHostedTests.optionID(.allowAlways)),
        PermissionView.optionIdentifier(for: PermissionViewHostedTests.optionID(.allowOnce)),
      ])
  }

  // MARK: - Return

  /// A production change that fails this test: the card has a default
  /// action, such as Approve Request, so Return on a focused card answers
  /// the request without a read (D259).
  @Test func returnOnAFocusedPermissionCardAnswersNothing() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let starts = ReportRecorder<String>()
    let harness = Self.mount(session, system: system, starts: starts.report)
    defer { harness.close() }
    let request = try await Self.receive(in: session, rendering: harness)
    try RequestCardKeysHostedTests.focusCard(
      AgentScopeKind.request(request.id), of: session, system: system, in: harness)

    try harness.sendKey(.return)

    #expect(starts.values.isEmpty)
    #expect(session.model.pendingPermissions.map(\.id) == [request.id])
  }

  /// A production change that fails this test: Return on a focused option
  /// button runs nothing, or another option. The card has no default action
  /// (D259), so Return on a focused button runs the Press command of the
  /// button (`control.press`), as Space does: the person chose the button
  /// that has the focus (card ^r35tfdm).
  @Test func returnOnAFocusedOptionButtonPressesIt() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let starts = ReportRecorder<String>()
    let harness = Self.mount(session, system: system, starts: starts.report)
    defer { harness.close() }
    let request = try await Self.receive(in: session, rendering: harness)
    let card = AgentCommandScopeHostedTests.path(of: AgentScopeKind.request(request.id), in: session.model)
    let button = card.appending(AgentScopeKind.permissionOption(PermissionViewHostedTests.optionID(.allowOnce)))
    try #require(system.geometry.requestFocus(at: button))
    harness.render()
    try harness.requireKeyboardFocusOutsideText()

    try harness.sendKey(.return)
    // The command starts the answer in the same step as the key, so a key
    // that ran no command stops the test here.
    try #require(starts.values == [ScriptedSession.permissionMethod])
    let result = await session.result(ofRequest: Self.requestID)

    #expect(result == (try PermissionViewHostedTests.selectedResult(.allowOnce)))
  }

  // MARK: - Approve and Switch to Auto Mode

  /// A production change that fails this test: the button calls the session
  /// model itself, and runs no command, or the command sets the mode first.
  @Test func theSwitchToAutoButtonRunsItsCommand() async throws {
    let session = try await PermissionViewHostedTests.openSessionInAskMode()
    defer { session.close() }
    let starts = ReportRecorder<String>()
    let harness = Self.mount(session, system: CommandSystem(), starts: starts.report)
    defer { harness.close() }
    _ = try await Self.receive(in: session, rendering: harness)
    harness.expectButton(
      identifier: PermissionView.switchToAutoIdentifier, label: "Approve and Switch to Auto Mode")

    try harness.perform(.press, on: PermissionView.switchToAutoIdentifier)
    // The command starts both requests in the same step as the press.
    try #require(starts.values == [ScriptedSession.permissionMethod, Self.setConfigOptionMethod])
    let result = await session.result(ofRequest: Self.requestID)

    #expect(result == (try PermissionViewHostedTests.selectedResult(.allowOnce)))
  }

  // MARK: - Terminal

  /// A production change that fails this test: the terminal link toggles
  /// the terminal itself, and runs no command.
  @Test func theTerminalLinkRunsShowTerminalAndThenShowsHideTerminal() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let harness = Self.mount(session, system: CommandSystem(), starts: ReportRecorder<String>().report)
    defer { harness.close() }
    try await session.sendUpdate(
      #"""
      {"sessionUpdate": "terminal_update", "terminalId": "\#(PermissionViewHostedTests.terminalID)",
       "command": "\#(PermissionViewHostedTests.command)"}
      """#)
    _ = try await Self.receive(
      PermissionViewHostedTests.makeParams(subject: PermissionViewHostedTests.commandSubject), in: session,
      rendering: harness)
    #expect(harness.element(identifier: PermissionView.terminalLinkIdentifier)?.label == "Show Terminal")

    try harness.perform(.press, on: PermissionView.terminalLinkIdentifier)

    #expect(harness.element(identifier: TerminalView.identifier) != nil)
    #expect(harness.element(identifier: PermissionView.terminalLinkIdentifier)?.label == "Hide Terminal")
  }
}
