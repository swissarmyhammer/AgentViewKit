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

/// Hosted tests of the keys of a request card in the ``RequestDeck`` of a
/// thread, through the key router of the window (`.commandKeyRouting()`).
///
/// User rule of EditorKit ^d6xz3gm: each key that is not a typed character
/// goes key → keymap → command. Esc is Cancel (`edit.cancel`) at the scope of
/// the card. Return is Submit Answer (`agent.submitElicitation`) at the
/// scope of an elicitation form, and it is available only while the form is
/// complete. A text input in the form keeps the text meaning of its keys:
/// Return in a multi-line answer field makes a new line.
@Suite(.serialized, .hostedSerially) @MainActor struct RequestCardKeysHostedTests {
  /// The JSON-RPC id of the request of the agent.
  static let requestID = 100

  /// The answer of the `name` field of a complete form.
  static let name = "Ada"

  /// The JSON text of a property schema of a one-line text field whose
  /// default is ``name``.
  static let namedProperty = #"{"type": "string", "title": "Name", "maxLength": 40, "default": "\#(name)"}"#

  /// The text of the default of the multi-line `note` field.
  static let note = "First line"

  /// The JSON text of a property schema of a multi-line text field
  /// (`maxLength` above ``ElicitationTextField/multiLineThreshold``) whose
  /// default is ``note``.
  static let noteProperty =
    #"{"type": "string", "title": "Note", "maxLength": 1000, "default": "\#(note)"}"#

  /// The params of a complete form: the required `name` field with a valid
  /// default.
  static var completeParams: String {
    ElicitationViewHostedTests.makeFormParams(properties: ["name": namedProperty], required: ["name"])
  }

  /// The params of a complete form with only the optional multi-line `note`
  /// field, whose default is not empty.
  static var noteParams: String {
    ElicitationViewHostedTests.makeFormParams(properties: ["note": noteProperty])
  }

  /// Shows the thread and the deck of `session` in the agent command scope
  /// of the session, under `system` and the key router of the window.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - system: The command system of the window.
  /// - Returns: The harness.
  static func mount(_ session: ScriptedSession, system: CommandSystem) -> HostedViewHarness<some View> {
    let harness = HostedViewHarness(size: AgentCommandScopeHostedTests.windowSize) {
      VStack {
        AgentThreadView(session: session.model, connection: session.connection)
        RequestDeck(session: session.model)
      }
      .accessibilityFocusScope()
      .agentCommandScope(session: session.model)
      .environment(\.sessionModel, session.model)
      .commandKeyRouting()
      .commandSystem(system)
      .transaction { $0.disablesAnimations = true }
    }
    harness.render()
    return harness
  }

  /// Lands the focus on the card of `item`, and requires that no text input
  /// has the keyboard focus.
  ///
  /// - Parameters:
  ///   - item: The segment of the scope of the card.
  ///   - session: The scripted session.
  ///   - system: The command system of the window.
  ///   - harness: The harness that shows the deck.
  /// - Throws: An issue when EditorKit does not land the focus.
  static func focusCard(
    _ item: FocusSegment, of session: ScriptedSession, system: CommandSystem,
    in harness: HostedViewHarness<some View>
  ) throws {
    let card = AgentCommandScopeHostedTests.path(of: item, in: session.model)
    try #require(system.geometry.requestFocus(at: card))
    harness.render()
    try harness.requireKeyboardFocusOutsideText()
  }

  /// Gets an elicitation with `params` from the agent and renders its card.
  ///
  /// - Parameters:
  ///   - params: The JSON text of the params of the request.
  ///   - session: The scripted session.
  ///   - harness: The harness that shows the deck.
  /// - Returns: The pending elicitation.
  /// - Throws: The error of the transport.
  static func receiveElicitation(
    _ params: String, in session: ScriptedSession, rendering harness: HostedViewHarness<some View>
  ) async throws -> PendingElicitation {
    let pending = try await session.receiveElicitation(id: requestID, params: params)
    harness.render()
    return pending
  }

  // MARK: - Esc

  /// A production change that fails this test: the permission card binds no
  /// Cancel at its scope, so Esc on the card does not cancel the request.
  @Test func escapeOnAPermissionCardCancelsTheRequest() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session, system: system)
    defer { harness.close() }
    let request = try await session.sendPermissionRequest(id: Self.requestID, rendering: harness)
    try Self.focusCard(AgentScopeKind.request(request), of: session, system: system, in: harness)

    try harness.sendKey(.escape)
    let result = await session.result(ofRequest: Self.requestID)

    #expect(result == (try JSONValue(json: #"{"outcome": {"outcome": "cancelled"}}"#)))
    #expect(session.model.pendingPermissions.isEmpty)
  }

  /// A production change that fails this test: the elicitation form binds no
  /// Cancel at the scope of its card, so Esc on the card does not cancel the
  /// elicitation.
  @Test func escapeOnAnElicitationCardCancelsTheElicitation() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session, system: system)
    defer { harness.close() }
    let pending = try await Self.receiveElicitation(
      ElicitationFieldErrorsHostedTests.requiredNameParams, in: session, rendering: harness)
    try Self.focusCard(AgentScopeKind.elicitation(pending.id), of: session, system: system, in: harness)

    try harness.sendKey(.escape)

    let result = try await session.resultOfAnsweredElicitation(ofRequest: Self.requestID)
    #expect(result == (try JSONValue(json: #"{"action": "cancel"}"#)))
  }

  // MARK: - Return

  /// A production change that fails this test: the elicitation form binds no
  /// Submit Answer to Return at the scope of its card, so Return on the card
  /// of a complete form sends nothing.
  @Test func returnOnACompleteElicitationSubmitsTheAnswers() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session, system: system)
    defer { harness.close() }
    let pending = try await Self.receiveElicitation(Self.completeParams, in: session, rendering: harness)
    try Self.focusCard(AgentScopeKind.elicitation(pending.id), of: session, system: system, in: harness)

    try harness.sendKey(.return)

    let result = try await session.resultOfAnsweredElicitation(ofRequest: Self.requestID)
    #expect(result == (try JSONValue(json: #"{"action": "accept", "content": {"name": "\#(Self.name)"}}"#)))
  }

  /// A production change that fails this test: Submit Answer is available
  /// while a required field has no answer, so Return on the card sends an
  /// answer that is not complete.
  @Test func returnOnAnIncompleteElicitationSendsNothing() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session, system: system)
    defer { harness.close() }
    let pending = try await Self.receiveElicitation(
      ElicitationFieldErrorsHostedTests.requiredNameParams, in: session, rendering: harness)
    try Self.focusCard(AgentScopeKind.elicitation(pending.id), of: session, system: system, in: harness)

    try harness.sendKey(.return)
    harness.render()

    #expect(session.model.pendingElicitations.map(\.id) == [pending.id])
    #expect(session.agent.response(to: Double(Self.requestID)) == nil)
  }

  /// A production change that fails this test: Return in a multi-line answer
  /// field reaches Submit Answer of the card, so it sends the form and makes
  /// no new line.
  @Test func returnInAMultiLineAnswerFieldInsertsANewLine() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session, system: system)
    defer { harness.close() }
    let pending = try await Self.receiveElicitation(Self.noteParams, in: session, rendering: harness)
    let textView = try SingleLineFieldChecks.textView(
      identifier: ElicitationFieldView.controlIdentifier(for: "note"), in: harness)
    try #require(harness.window.makeFirstResponder(textView))
    harness.render()
    try #require(textView.string == Self.note)

    try harness.sendKey(.return)
    harness.render()

    #expect(textView.string.contains("\n"))
    #expect(textView.string.replacingOccurrences(of: "\n", with: "") == Self.note)
    #expect(session.model.pendingElicitations.map(\.id) == [pending.id])
    #expect(session.agent.response(to: Double(Self.requestID)) == nil)
  }
}
