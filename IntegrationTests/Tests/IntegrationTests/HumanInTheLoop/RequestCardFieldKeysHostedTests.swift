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

/// Hosted tests of the commands that the keys run on the sign-in card of a
/// connection (``RequestDeck/init(connection:)``), when the focus is on the
/// card and when the focus is in a text field of the card, through the key
/// router of the window (`.commandKeyRouting()`).
///
/// The user's rule (TestudoApp decisions D137 (d), D255 (c)): a key runs a
/// command, and the keymap binds the key. In a text field of the CUA keymap,
/// Esc is Cancel Edit (`edit.cancel`), Return is Commit Edit (`edit.commit`),
/// ⌘Return is Submit Now (`edit.submitNow`), and ⇧Return is Insert New Line
/// (`edit.insertNewline`). With no in-place edit, Cancel Edit is not
/// available, and the key goes on to the scope of the card. At the scope of
/// the card, Return is Submit Answer (`agent.submitElicitation`) and Esc is
/// Cancel Request (`edit.cancel` of the card).
///
/// The multi-line form is the login form of
/// ``ScriptedSession/loginRequestedSchema``: one optional text field `code`
/// with no `maxLength`. The one-line form has one optional text field `name`
/// with a `maxLength` of 40. Both forms are complete with no answer.
@Suite(.serialized, .hostedSerially) @MainActor struct RequestCardFieldKeysHostedTests {
  /// The name of the multi-line field of the login form.
  static let multiLineField = "code"

  /// The name of the one-line field of ``oneLineSchema``.
  static let oneLineField = "name"

  /// The text that a test types into a field.
  static let typed = "abc"

  /// The JSON text of the schema of a form with one optional one-line text
  /// field ``oneLineField`` with no default.
  static let oneLineSchema =
    #"{"type": "object", "properties": {"\#(oneLineField)": {"type": "string", "title": "Name", "maxLength": 40}}}"#

  /// The response of an accepted form whose field `field` holds ``typed``.
  ///
  /// - Parameter field: The name of the field.
  /// - Returns: The `result` member of the response.
  /// - Throws: The error of the JSON parse.
  static func acceptedResult(of field: String) throws -> JSONValue {
    try JSONValue(json: #"{"action": "accept", "content": {"\#(field)": "\#(typed)"}}"#)
  }

  /// The response of a cancelled elicitation.
  static var cancelledResult: JSONValue {
    get throws { try JSONValue(json: #"{"action": "cancel"}"#) }
  }

  /// A sign-in card on the screen, under the key router of the window.
  struct SignIn {
    /// The scripted session whose agent asks for the sign-in.
    let session: ScriptedSession
    /// The command system of the window.
    let system: CommandSystem
    /// The task of the login. It ends when the agent answers.
    let login: Task<Void, any Error>
    /// The pending elicitation of the card.
    let pending: PendingElicitation
  }

  /// Opens a session whose agent asks for a sign-in with `schema`, shows the
  /// deck of the connection, and starts the login.
  ///
  /// - Parameter schema: The JSON text of the `requestedSchema` of the form.
  /// - Returns: The sign-in and the harness that shows the deck.
  /// - Throws: An issue when no card shows, or the error of the session.
  static func showSignIn(
    schema: String
  ) async throws -> (SignIn, HostedViewHarness<some View>) {
    let session = try await ScriptedSession.openWithLoginElicitation(
      id: ConnectionCommandScopeHostedTests.requestID, requestedSchema: schema)
    let system = CommandSystem()
    let harness = ConnectionCommandScopeHostedTests.mount(session.connection, system: system)
    let connection = session.connection
    let login = session.startLogin()
    await harness.renderAfter { !connection.pendingRequests.isEmpty }
    let pending = try #require(connection.pendingElicitations.first)
    return (SignIn(session: session, system: system, login: login, pending: pending), harness)
  }

  /// Lands the focus on the card, as a jump or a nav move does.
  ///
  /// - Parameters:
  ///   - signIn: The sign-in card.
  ///   - harness: The harness that shows the deck.
  /// - Throws: An issue when EditorKit does not land the focus.
  static func land(on signIn: SignIn, in harness: HostedViewHarness<some View>) throws {
    let path = ConnectionCommandScopeHostedTests.cardPath(of: signIn.pending)
    try #require(signIn.system.geometry.requestFocus(at: path))
    harness.render()
  }

  /// Gives the first responder to the text view of `field`, and types
  /// ``typed`` into it.
  ///
  /// - Parameters:
  ///   - field: The name of the field.
  ///   - harness: The harness that shows the deck.
  /// - Returns: The text view.
  /// - Throws: An issue when the text view does not take the typed text.
  static func type(into field: String, in harness: HostedViewHarness<some View>) throws -> NSTextView {
    try RequestCardKeysHostedTests.focusField(field, typing: typed, in: harness)
  }

  /// Requires that the card still waits for an answer and that the agent got
  /// no response.
  ///
  /// - Parameters:
  ///   - signIn: The sign-in card.
  ///   - sourceLocation: The location of the caller, for the failure.
  /// - Throws: An issue when the card has gone or the agent got a response.
  static func requireCardWaits(
    _ signIn: SignIn, sourceLocation: SourceLocation = #_sourceLocation
  ) throws {
    try #require(
      signIn.session.connection.pendingElicitations.map(\.id) == [signIn.pending.id],
      sourceLocation: sourceLocation)
    try #require(
      RequestCardKeysHostedTests.responses(in: signIn.session).isEmpty, sourceLocation: sourceLocation)
  }

  /// Ends the login after the key answered the card, and gives the response
  /// of the elicitation (``ConnectionCommandScopeHostedTests/resultAfterLogin(of:login:)``).
  ///
  /// - Parameter signIn: The sign-in card.
  /// - Returns: The `result` member of the response, or `nil`.
  /// - Throws: An issue when the card still waits, or the error of the login.
  static func result(of signIn: SignIn) async throws -> JSONValue? {
    try await ConnectionCommandScopeHostedTests.resultAfterLogin(of: signIn.session, login: signIn.login)
  }

  // MARK: - The focus on the card

  /// A production change that fails this test: a landing on the card gives
  /// the keyboard focus to the multi-line text view of the form, which the
  /// card scope records as its own text view, and not to the card.
  @Test func landingOnACardWithAMultiLineFieldGivesTheKeyboardFocusToTheCard() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }

    try Self.land(on: signIn, in: harness)

    try harness.requireKeyboardFocusOutsideText()
  }

  /// A production change that fails this test: the landing leaves the focus
  /// in the multi-line field, so Return makes a new line and does not run
  /// Submit Answer of the card.
  @Test func returnOnACardWithAMultiLineFieldRunsSubmitAnswer() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    try Self.land(on: signIn, in: harness)

    try harness.sendKey(.return)

    let result = try await Self.result(of: signIn)
    #expect(result?["action"] == .string("accept"))
  }

  /// A production change that fails this test: the landing leaves the focus
  /// in the multi-line field, and Esc stops in the field, so it does not run
  /// Cancel Request of the card.
  @Test func escapeOnACardWithAMultiLineFieldRunsCancelRequest() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    try Self.land(on: signIn, in: harness)

    try harness.sendKey(.escape)

    let result = try await Self.result(of: signIn)
    #expect(result == (try Self.cancelledResult))
  }

  // MARK: - A multi-line field

  /// A production change that fails this test: ⌘Return in a multi-line
  /// field reaches no command, so the card sends no answer.
  @Test func commandReturnInAMultiLineFieldRunsSubmitAnswer() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    _ = try Self.type(into: Self.multiLineField, in: harness)

    try harness.sendKey(.return, modifiers: .command)

    let result = try await Self.result(of: signIn)
    #expect(result == (try Self.acceptedResult(of: Self.multiLineField)))
  }

  /// A production change that fails this test: the multi-line field has no
  /// in-place edit, so Return is Insert New Line and not Commit Edit.
  @Test func returnInAMultiLineFieldRunsCommitEdit() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    let textView = try Self.type(into: Self.multiLineField, in: harness)

    try harness.sendKey(.return)
    harness.render()

    #expect(textView.string == Self.typed)
    try Self.requireCardWaits(signIn)
  }

  /// A production change that fails this test: ⇧Return in a multi-line
  /// field commits the edit or sends the form, and makes no new line.
  @Test func shiftReturnInAMultiLineFieldRunsInsertNewLine() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    let textView = try Self.type(into: Self.multiLineField, in: harness)

    try harness.sendKey(.return, modifiers: .shift)
    harness.render()

    #expect(textView.string == Self.typed + "\n")
    try Self.requireCardWaits(signIn)
  }

  /// A production change that fails this test: the multi-line field has no
  /// in-place edit, so Esc goes past the field to Cancel Request of the card
  /// and does not put back the text of the focus-in.
  @Test func escapeInAMultiLineFieldWithAnEditRunsCancelEdit() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    let textView = try Self.type(into: Self.multiLineField, in: harness)

    try harness.sendKey(.escape)
    harness.render()

    try Self.requireCardWaits(signIn)
    #expect(textView.string.isEmpty)
    try harness.requireKeyboardFocusOutsideText()
  }

  /// A production change that fails this test: after Cancel Edit of the
  /// multi-line field, no edit is in progress, but Esc does not reach Cancel
  /// Request of the card.
  @Test func escapeAfterACancelEditInAMultiLineFieldRunsCancelRequest() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    _ = try Self.type(into: Self.multiLineField, in: harness)
    try harness.sendKey(.escape)
    harness.render()
    try Self.requireCardWaits(signIn)

    try harness.sendKey(.escape)

    let result = try await Self.result(of: signIn)
    #expect(result == (try Self.cancelledResult))
  }

  // MARK: - A one-line field

  /// A production change that fails this test: ⌘Return in a one-line field
  /// ends the edit and does not run Submit Answer of the card.
  @Test func commandReturnInAOneLineFieldRunsSubmitAnswer() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: Self.oneLineSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    _ = try Self.type(into: Self.oneLineField, in: harness)

    try harness.sendKey(.return, modifiers: .command)

    let result = try await Self.result(of: signIn)
    #expect(result == (try Self.acceptedResult(of: Self.oneLineField)))
  }

  /// A production change that fails this test: Esc in a one-line field with
  /// an edit goes past Cancel Edit to Cancel Request of the card.
  @Test func escapeInAOneLineFieldWithAnEditRunsCancelEdit() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: Self.oneLineSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    let textView = try Self.type(into: Self.oneLineField, in: harness)

    try harness.sendKey(.escape)
    harness.render()

    try Self.requireCardWaits(signIn)
    #expect(textView.string.isEmpty)
    try harness.requireKeyboardFocusOutsideText()
  }

  /// A production change that fails this test: after Cancel Edit of the
  /// one-line field, no edit is in progress, but Esc does not reach Cancel
  /// Request of the card.
  @Test func escapeAfterACancelEditInAOneLineFieldRunsCancelRequest() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: Self.oneLineSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    _ = try Self.type(into: Self.oneLineField, in: harness)
    try harness.sendKey(.escape)
    harness.render()
    try Self.requireCardWaits(signIn)

    try harness.sendKey(.escape)

    let result = try await Self.result(of: signIn)
    #expect(result == (try Self.cancelledResult))
  }
}
