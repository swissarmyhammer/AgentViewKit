import AgentViewKitStyle
import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// Hosted tests of the agent command scope of a connection
/// (``SwiftUI/View/agentCommandScope(connection:)``), through the key router
/// of the window (`.commandKeyRouting()`).
///
/// With no session, the connection deck (``RequestDeck/init(connection:)``)
/// shows the sign-in form of `auth/login`. In the connection scope, the card
/// of the form has its own scope, so Esc is Cancel (`edit.cancel`) of the
/// card and Return is Submit Answer (`agent.submitElicitation`) of the
/// complete form. In the agent command scope of a session, the connection
/// scope adds no scope.
///
/// The scripted agent reads the next frame only after it sends its held
/// answer to `auth/login`. Thus each key test lets the login end before it
/// waits for the response to the elicitation.
@Suite(.serialized, .hostedSerially) @MainActor struct ConnectionCommandScopeHostedTests {
  /// The JSON-RPC id of the elicitation request of the agent.
  static let requestID = 100

  /// The id of the connection scope.
  static let connectionID = "demo-acp"

  /// The JSON text of the schema of a complete sign-in form: the required
  /// one-line field `name`, whose default is
  /// ``RequestCardKeysHostedTests/name``.
  ///
  /// The field is one line, so a landing on the card gives the keyboard focus
  /// to the card and not to a text view in it.
  static let signInSchema =
    #"{"type": "object", "properties": {"name": \#(RequestCardKeysHostedTests.namedProperty)}, "required": ["name"]}"#

  /// Shows the deck of `connection` in the connection scope, under `system`
  /// and the key router of the window. No session scope is in the window.
  ///
  /// - Parameters:
  ///   - connection: The connection model.
  ///   - system: The command system of the window.
  /// - Returns: The harness.
  static func mount(_ connection: ConnectionModel, system: CommandSystem) -> HostedViewHarness<some View> {
    let harness = HostedViewHarness(size: AgentCommandScopeHostedTests.windowSize) {
      VStack {
        RequestDeck(connection: connection)
        Spacer()
      }
      .accessibilityFocusScope()
      .agentCommandScope(connection: connectionID)
      .commandKeyRouting()
      .commandSystem(system)
      .transaction { $0.disablesAnimations = true }
    }
    harness.render()
    return harness
  }

  /// The path of the scope of the card of `pending` in the connection scope:
  /// the card is in the scope of the request deck.
  ///
  /// - Parameter pending: The pending elicitation of the card.
  /// - Returns: The path
  ///   `agentConnection:<id>/agentRequestDeck/agentElicitation:<uuidString>`.
  static func cardPath(of pending: PendingElicitation) -> FocusPath {
    AgentKeyScope.requestDeck.path(inThreadAt: .root(AgentScopeKind.connection(connectionID)))
      .appending(AgentScopeKind.elicitation(pending.id))
  }

  /// Starts the login, waits for the sign-in card, and lands the focus on
  /// the card. No text input has the keyboard focus then.
  ///
  /// - Parameters:
  ///   - session: The scripted session whose agent asks for the sign-in.
  ///   - system: The command system of the window.
  ///   - harness: The harness that shows the deck.
  /// - Returns: The task of the login. It ends when the agent answers.
  /// - Throws: An issue when no card shows or EditorKit does not land the
  ///   focus on it.
  static func focusSignInCard(
    of session: ScriptedSession, system: CommandSystem, in harness: HostedViewHarness<some View>
  ) async throws -> Task<Void, any Error> {
    let connection = session.connection
    let login = session.startLogin()
    await harness.renderAfter { !connection.pendingRequests.isEmpty }
    let pending = try #require(connection.pendingElicitations.first)
    try #require(system.geometry.requestFocus(at: cardPath(of: pending)))
    harness.render()
    try harness.requireKeyboardFocusOutsideText()
    return login
  }

  /// Requires that the connection model holds no pending elicitation, lets
  /// the login end, and then waits for the response of the elicitation.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - login: The task of the login.
  /// - Returns: The `result` member of the response, or `nil` when the
  ///   agent has no response with a `result` member.
  /// - Throws: An issue when the connection model holds a pending
  ///   elicitation, or the error of the login.
  static func resultAfterLogin(
    of session: ScriptedSession, login: Task<Void, any Error>
  ) async throws -> JSONValue? {
    // The connection model removes an answered elicitation in the same step
    // as the answer, so a key that did not answer stops the test here.
    try #require(session.connection.pendingElicitations.isEmpty)
    session.agent.releaseHeldAnswer()
    try await login.boundedValue()
    return await session.result(ofRequest: requestID)
  }

  /// A production change that fails this test: the connection scope gives
  /// the card no scope of its own, so Esc on the sign-in card does not
  /// cancel the elicitation.
  @Test func escapeOnASignInCardInTheConnectionScopeCancelsTheElicitation() async throws {
    let session = try await ScriptedSession.openWithLoginElicitation(
      id: Self.requestID, requestedSchema: Self.signInSchema)
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session.connection, system: system)
    defer { harness.close() }
    let login = try await Self.focusSignInCard(of: session, system: system, in: harness)

    try harness.sendKey(.escape)

    let result = try await Self.resultAfterLogin(of: session, login: login)
    #expect(result == (try JSONValue(json: #"{"action": "cancel"}"#)))
  }

  /// A production change that fails this test: the connection scope gives
  /// the card no scope of its own, so Return on the complete sign-in form
  /// sends nothing.
  @Test func returnOnASignInCardInTheConnectionScopeSubmitsTheAnswer() async throws {
    let session = try await ScriptedSession.openWithLoginElicitation(
      id: Self.requestID, requestedSchema: Self.signInSchema)
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session.connection, system: system)
    defer { harness.close() }
    let login = try await Self.focusSignInCard(of: session, system: system, in: harness)

    try harness.sendKey(.return)

    let result = try await Self.resultAfterLogin(of: session, login: login)
    #expect(
      result
        == (try JSONValue(
          json: #"{"action": "accept", "content": {"name": "\#(RequestCardKeysHostedTests.name)"}}"#)))
  }

  /// A production change that fails this test: the connection scope
  /// registers the verbs of a session (``AgentCommandVerb``), so a verb such
  /// as Stop (`agent.cancel`) or Send Message (`agent.send`) resolves at the
  /// sign-in card and shows in the menus.
  @Test func aSignInCardInTheConnectionScopeResolvesNoVerbOfASession() async throws {
    let session = try await ScriptedSession.openWithLoginElicitation(
      id: Self.requestID, requestedSchema: Self.signInSchema)
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session.connection, system: system)
    defer { harness.close() }
    let login = try await Self.focusSignInCard(of: session, system: system, in: harness)
    let pending = try #require(session.connection.pendingElicitations.first)
    let sessionVerbs = Set(AgentCommandVerb.allCases.map(\.id))

    let eligible = system.registry.eligible(path: Self.cardPath(of: pending)).map(\.id)

    #expect(eligible.filter(sessionVerbs.contains).isEmpty)
    // Cancels the elicitation, so that the login ends before the session
    // closes.
    try harness.sendKey(.escape)
    _ = try await Self.resultAfterLogin(of: session, login: login)
  }

  /// A production change that fails this test: a connection scope in the
  /// agent command scope of a session adds its own segment, so the cards of
  /// the session deck get another path, and the keys of the session scope,
  /// such as Previous and Next Request, do not bind at the deck.
  @Test func aConnectionScopeInASessionScopeAddsNoScope() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let probe = ScopePathProbe()
    let harness = HostedViewHarness(size: AgentCommandScopeHostedTests.windowSize) {
      ScopePathReader(probe: probe)
        .agentCommandScope(connection: Self.connectionID)
        .agentCommandScope(session: session.model)
        .commandSystem(CommandSystem())
    }
    defer { harness.close() }
    harness.render()

    #expect(probe.path == AgentCommandScopeHostedTests.path(of: session.model))
  }
}

/// The path of the nearest enclosing command scope of a view.
@MainActor final class ScopePathProbe {
  /// The path of the nearest enclosing scope, or `nil` above each scope.
  var path: FocusPath?

  /// Keeps the newest path.
  ///
  /// - Parameter path: The path of the nearest enclosing scope, or `nil`.
  func record(_ path: FocusPath?) {
    self.path = path
  }
}

/// A view with no size that writes the path of its nearest enclosing command
/// scope (`\.commandScopePath`) to its probe.
private struct ScopePathReader: View {
  /// The probe that gets the path.
  let probe: ScopePathProbe

  /// The path of the nearest enclosing command scope.
  @Environment(\.commandScopePath) private var path

  var body: some View {
    let _ = probe.record(path)
    Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
  }
}
