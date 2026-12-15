import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorSwiftUI
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// Hosted tests of the commands of the sign-in card of a connection
/// (``RequestDeck/init(connection:)``), and of the keys that the keymap binds
/// to them, when the focus is on the card and when the focus is in a text
/// field of the card, through the key router of the window
/// (`.commandKeyRouting()`). The user's rule (TestudoApp decisions D137 (d),
/// D255 (c), card ^jsjt7y8): each action is a command, and a key is only a
/// binding of the keymap.
///
/// The commands of the card:
///
/// - Send Answer (`agent.submitElicitation`): available while the form is
///   valid. It commits the in-place edit of the field that has the focus, and
///   then sends the answers.
/// - Cancel Request (`edit.cancel` of the card): always available on a
///   waiting card. It dismisses the request (action `cancel`).
/// - Decline Request (`agent.declineElicitation`): it says no (action
///   `decline`).
///
/// The buttons of the card run the same commands. The commands of a field are
/// the EditorKit edit rows: Commit Edit keeps the edit and sends nothing,
/// Insert New Line is in a multi-line field only, and Cancel Edit, available
/// only while an edit is in progress, puts the text back and leaves the
/// field.
///
/// The keymap: Return is Send Answer at the scope of the card, also in a
/// one-line or a multi-line field. Command-Return is a second key of Send
/// Answer. Shift-Return is Insert New Line. Esc is Cancel Edit, and with no
/// edit in progress it goes on to Cancel Request. A landing on the card gives
/// the keyboard focus to the card, and not to a field.
///
/// The tests of the commands run each command with no key (a perform of the
/// registry at the path of the card, or of a field). The tests of the keys
/// send each key through the key path of the window.
///
/// The multi-line form is the login form of
/// ``ScriptedSession/loginRequestedSchema``: one optional text field `code`
/// with no `maxLength`. The one-line form has one optional text field `name`
/// with a `maxLength` of 40. Both forms are complete with no answer.
///
/// Cancel Edit leaves the field with `nav.drillOut`, a command that the host
/// registers (EditorKit `registerNavCommands`), so the window of each test
/// registers the `nav.*` commands at the connection scope, as a host does.
///
/// Return and Command-Return in a field reach Send Answer because the card
/// binds it with EditorKit `takesReturnInFields`: the field yields both keys
/// to the default action of the card while Send Answer is available.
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
  /// deck of the connection with the `nav.*` commands of a host, and starts
  /// the login.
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
    registerNavCommands(
      controller: NavModeController(system: system),
      layer: .root(AgentScopeKind.connection(ConnectionCommandScopeHostedTests.connectionID)),
      into: &system.registry)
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

  /// The path of the editor scope of a bare multi-line `EditorView` in the
  /// card, which EditorKit mounts while its text view has the focus: the
  /// path where a key in the multi-line field enters the keymap.
  ///
  /// - Parameter signIn: The sign-in card.
  /// - Returns: `<card>/editor`.
  static func multiLineFieldPath(of signIn: SignIn) -> FocusPath {
    ConnectionCommandScopeHostedTests.cardPath(of: signIn.pending).appending(FocusSegment(kind: "editor"))
  }

  /// Runs the command `id` with no key, at `path` or at the path of the card.
  ///
  /// - Parameters:
  ///   - id: The command.
  ///   - signIn: The sign-in card.
  ///   - path: The path of the invocation, or `nil` for the path of the card.
  /// - Returns: Whether a command ran.
  static func perform(_ id: CommandID, on signIn: SignIn, at path: FocusPath? = nil) -> Bool {
    signIn.system.registry.perform(id, at: path ?? ConnectionCommandScopeHostedTests.cardPath(of: signIn.pending))
  }

  // MARK: - The commands of the card, with no key

  /// A production change that fails this test: the card binds no Send
  /// Answer at its scope, so the command sends nothing.
  @Test func submitAnswerSendsTheAnswers() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }

    #expect(Self.perform(.submitElicitation, on: signIn))

    let result = try await Self.result(of: signIn)
    #expect(result?["action"] == .string("accept"))
  }

  /// A production change that fails this test: Send Answer from a field
  /// sends the answers without the in-place edit of the field.
  @Test func submitAnswerFromAMultiLineFieldSendsItsEdit() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    _ = try Self.type(into: Self.multiLineField, in: harness)

    #expect(Self.perform(.submitElicitation, on: signIn, at: Self.multiLineFieldPath(of: signIn)))

    let result = try await Self.result(of: signIn)
    #expect(result == (try Self.acceptedResult(of: Self.multiLineField)))
  }

  /// A production change that fails this test: Cancel Request of the card
  /// says no (action `decline`), or sends nothing, in place of the dismissal
  /// of the request (action `cancel`).
  @Test func cancelRequestDismissesTheRequest() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }

    #expect(Self.perform(.cancel, on: signIn))

    let result = try await Self.result(of: signIn)
    #expect(result == (try Self.cancelledResult))
  }

  /// A production change that fails this test: Decline Request of the card
  /// dismisses the request (action `cancel`), or sends nothing, in place of
  /// a no (action `decline`).
  @Test func declineRequestSaysNo() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }

    #expect(Self.perform(.declineElicitation, on: signIn))

    let result = try await Self.result(of: signIn)
    #expect(result == (try JSONValue(json: #"{"action": "decline"}"#)))
  }

  /// A production change that fails this test: the Send Answer button runs its
  /// own action, and not Send Answer of the card, so the button and the
  /// command can differ.
  @Test func theSubmitButtonRunsSubmitAnswer() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    let card = ConnectionCommandScopeHostedTests.cardPath(of: signIn.pending)
    let row = try #require(signIn.system.registry.row(of: .submitElicitation, at: card))
    #expect(row.keyHint.map(KeyChord.init) == KeyChord.return)

    try harness.perform(.press, on: ElicitationView.submitIdentifier)

    let result = try await Self.result(of: signIn)
    #expect(result?["action"] == .string("accept"))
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
  /// in the multi-line field, or the card binds no Return, so Return does
  /// not run Send Answer of the card.
  @Test func returnOnACardWithAMultiLineFieldRunsSubmitAnswer() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    try Self.land(on: signIn, in: harness)

    try harness.sendKey(.return)

    let result = try await Self.result(of: signIn)
    #expect(result?["action"] == .string("accept"))
  }

  /// A production change that fails this test: the card binds no
  /// Command-Return, so the second key of Send Answer runs nothing on the
  /// card.
  @Test func commandReturnOnACardRunsSubmitAnswer() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    try Self.land(on: signIn, in: harness)

    try harness.sendKey(.return, modifiers: .command)

    let result = try await Self.result(of: signIn)
    #expect(result?["action"] == .string("accept"))
  }

  /// A production change that fails this test: the landing leaves the focus
  /// in the multi-line field, and Esc stops in the field as Cancel Edit, so
  /// it does not run Cancel Request of the card.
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

  /// A production change that fails this test: Return in a multi-line field
  /// stays in the field as Commit Edit or Insert New Line, and does not reach
  /// Send Answer of the card.
  @Test func returnInAMultiLineFieldRunsSubmitAnswer() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    _ = try Self.type(into: Self.multiLineField, in: harness)

    try harness.sendKey(.return)

    let result = try await Self.result(of: signIn)
    #expect(result == (try Self.acceptedResult(of: Self.multiLineField)))
  }

  /// A production change that fails this test: Command-Return in a
  /// multi-line field stays in the field as Submit Now, and does not reach
  /// Send Answer of the card.
  @Test func commandReturnInAMultiLineFieldRunsSubmitAnswer() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    _ = try Self.type(into: Self.multiLineField, in: harness)

    try harness.sendKey(.return, modifiers: .command)

    let result = try await Self.result(of: signIn)
    #expect(result == (try Self.acceptedResult(of: Self.multiLineField)))
  }

  /// A production change that fails this test: Shift-Return in a multi-line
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
  }

  /// A production change that fails this test: Cancel Edit of the multi-line
  /// field does not leave the field (`nav.drillOut`), or the drill-out lands
  /// in the text view again, so the focus stays in the text view.
  @Test func cancelEditInAMultiLineFieldMovesTheFocusToTheCard() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: ScriptedSession.loginRequestedSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    _ = try Self.type(into: Self.multiLineField, in: harness)

    try harness.sendKey(.escape)
    harness.render()

    try Self.requireCardWaits(signIn)
    try harness.requireKeyboardFocusOutsideText()
  }

  /// A production change that fails this test: after Cancel Edit of the
  /// multi-line field, no edit is in progress, but Esc does not reach Cancel
  /// Request of the card.
  ///
  /// The multi-line field takes no scope focus (`.editorTakesScopeFocus(false)`),
  /// so EditorKit drills out of it from the path of the editor itself, and the
  /// focus stops at the card, where Esc is Cancel Request.
  @Test
  func escapeAfterACancelEditInAMultiLineFieldRunsCancelRequest() async throws {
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

  // MARK: - A check box of a multiple choice

  /// The title of the check box of the choice of ``multiChoiceSchema``.
  static let checkBoxTitle = "Alpha"

  /// The JSON text of the schema of a form with one optional multiple
  /// choice field `tags` with the choice `a`, titled ``checkBoxTitle``, which
  /// has a description.
  static let multiChoiceSchema = #"""
    {"type": "object", "properties": {"tags": {"type": "array", "title": "Tags",
     "items": {"anyOf": [{"const": "a", "title": "Alpha", "description": "The first."}]}}}}
    """#

  /// A production change that fails this test: Space on a focused check box
  /// of a choice does not run Press, so the choice stays off.
  @Test func spaceOnAFocusedCheckBoxTurnsItOn() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: Self.multiChoiceSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    let path = ConnectionCommandScopeHostedTests.cardPath(of: signIn.pending)
      .appending(.toggleField(title: Self.checkBoxTitle))
    try #require(signIn.system.geometry.requestFocus(at: path))
    harness.render()

    try harness.sendKey(.space)
    harness.render()
    try harness.sendKey(.return)

    let result = try await Self.result(of: signIn)
    #expect(result == (try JSONValue(json: #"{"action": "accept", "content": {"tags": ["a"]}}"#)))
  }

  // MARK: - A one-line field

  /// A production change that fails this test: Return in a one-line field
  /// ends the edit and does not run Send Answer of the card.
  @Test func returnInAOneLineFieldRunsSubmitAnswer() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: Self.oneLineSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    _ = try Self.type(into: Self.oneLineField, in: harness)

    try harness.sendKey(.return)

    let result = try await Self.result(of: signIn)
    #expect(result == (try Self.acceptedResult(of: Self.oneLineField)))
  }

  /// A production change that fails this test: Command-Return in a one-line
  /// field ends the edit and does not run Send Answer of the card.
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
  }

  /// A production change that fails this test: Cancel Edit of the one-line
  /// field does not drill out (`nav.drillOut`), so the focus stays in the
  /// text view.
  @Test func cancelEditInAOneLineFieldMovesTheFocusToTheCard() async throws {
    let (signIn, harness) = try await Self.showSignIn(schema: Self.oneLineSchema)
    defer { signIn.session.close() }
    defer { harness.close() }
    _ = try Self.type(into: Self.oneLineField, in: harness)

    try harness.sendKey(.escape)
    harness.render()

    try Self.requireCardWaits(signIn)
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
