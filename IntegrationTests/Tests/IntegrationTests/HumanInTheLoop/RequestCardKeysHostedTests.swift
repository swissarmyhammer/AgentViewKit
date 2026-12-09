import AgentViewKitDemoSupport
import AgentViewKitStyle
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
/// User rule of EditorKit ^d6xz3gm: each key that is not a typed character goes
/// key → keymap → command. Esc is Cancel (`edit.cancel`) at the scope of the
/// card. Return is Submit Answer (`agent.submitElicitation`), the default
/// action of an elicitation form (`StandardRole.defaultAction`) at the scope of
/// its card, and it is available only while the form is complete. While the
/// form is not complete, Return goes on to the default action of an enclosing
/// scope. A text input in the form keeps the text meaning of its keys: Return
/// in a multi-line answer field makes a new line.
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
  ///   - focus: The probe that gets the focused path of the window, the path
  ///     that the menu bar reads (`@FocusedValue(\.commandPath)`).
  /// - Returns: The harness.
  static func mount(
    _ session: ScriptedSession, system: CommandSystem, focus: FocusedPathProbe = FocusedPathProbe()
  ) -> HostedViewHarness<some View> {
    let harness = HostedViewHarness(size: AgentCommandScopeHostedTests.windowSize) {
      VStack {
        AgentThreadView(session: session.model, connection: session.connection)
        RequestDeck(session: session.model)
        FocusedPathReader(probe: focus)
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

  /// Shows the thread and the deck of `session` as ``mount(_:system:focus:)``
  /// does, with a default action of the host at the agent command scope
  /// (`.defaultActionCommand(_:title:isActive:_:)`).
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - system: The command system of the window.
  ///   - hostDefault: The count of the runs of the default action of the
  ///     host.
  /// - Returns: The harness.
  static func mount(
    _ session: ScriptedSession, system: CommandSystem, hostDefault: HostDefaultActionCount
  ) -> HostedViewHarness<some View> {
    let harness = HostedViewHarness(size: AgentCommandScopeHostedTests.windowSize) {
      VStack {
        AgentThreadView(session: session.model, connection: session.connection)
        RequestDeck(session: session.model)
      }
      .defaultActionCommand(HostDefaultActionCount.id, title: "Host Default") { hostDefault.count += 1 }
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

  /// The response frames that the agent received for the request
  /// ``requestID``.
  ///
  /// - Parameter session: The scripted session.
  /// - Returns: The frames, in arrival order.
  static func responses(in session: ScriptedSession, to id: Int = requestID) -> [JSONValue] {
    session.agent.received.filter { $0["method"] == nil && $0["id"] == .number(Double(id)) }
  }

  /// Gives the first responder to the text view of the field named `name`,
  /// and types `text` into it.
  ///
  /// - Parameters:
  ///   - text: The text to type, or `nil` to type nothing.
  ///   - name: The property name of the field.
  ///   - harness: The harness that shows the deck.
  /// - Returns: The text view.
  /// - Throws: An issue when no text view carries the control identifier of
  ///   the field, or it cannot take the first responder.
  static func focusField(
    _ name: String, typing text: String? = nil, in harness: HostedViewHarness<some View>
  ) throws -> NSTextView {
    let textView = try SingleLineFieldChecks.textView(
      identifier: ElicitationFieldView.controlIdentifier(for: name), in: harness)
    try #require(harness.window.makeFirstResponder(textView))
    harness.render()
    if let text {
      harness.type(text)
      harness.render()
      try #require(textView.string == text)
    }
    return textView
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

  /// A production change that fails this test: Esc in a one-line field with
  /// an open edit reaches Cancel of the card, so it cancels the elicitation
  /// in place of Cancel Edit of the field.
  @Test func escapeWithAnOpenFieldEditKeepsTheCard() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session, system: system)
    defer { harness.close() }
    let pending = try await Self.receiveElicitation(
      ElicitationFieldErrorsHostedTests.requiredNameParams, in: session, rendering: harness)
    _ = try Self.focusField("name", typing: Self.name, in: harness)

    try harness.sendKey(.escape)
    harness.render()

    #expect(session.model.pendingElicitations.map(\.id) == [pending.id])
    #expect(Self.responses(in: session).isEmpty)
  }

  /// A production change that fails this test: each card binds Cancel at one
  /// shared path, so Esc on the focused form card cancels the other card.
  @Test func withTwoCardsEscapeCancelsOnlyTheFocusedFormCard() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session, system: system)
    defer { harness.close() }
    let permissionID = Self.requestID + 1
    _ = try await session.sendPermissionRequest(id: permissionID, rendering: harness)
    let pending = try await Self.receiveElicitation(
      ElicitationFieldErrorsHostedTests.requiredNameParams, in: session, rendering: harness)
    try harness.perform(.press, on: RequestDeck.nextIdentifier)
    harness.render()
    try #require(session.model.frontRequestID == pending.id)
    try Self.focusCard(AgentScopeKind.elicitation(pending.id), of: session, system: system, in: harness)

    try harness.sendKey(.escape)

    let result = try await session.resultOfAnsweredElicitation(ofRequest: Self.requestID)
    #expect(result == (try JSONValue(json: #"{"action": "cancel"}"#)))
    #expect(session.model.pendingPermissions.count == 1)
    #expect(Self.responses(in: session, to: permissionID).isEmpty)
  }

  // MARK: - Host scope

  /// A production change that fails this test: a card in a host scope that
  /// is not the scope of the card binds Cancel or Submit Answer at the path
  /// of the host. Then the last card takes the keys of each other card, and
  /// the Cancel of the host goes away.
  @Test func cardsInAHostScopeBindNothingAndKeepTheCancelOfTheHost() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let hostCancels = HostCancelCount()
    let permission = try await session.receivePermissionRequest(
      id: Self.requestID + 1, params: PermissionViewHostedTests.makeParams())
    let elicitation = try await session.receiveElicitation(id: Self.requestID, params: Self.completeParams)
    let harness = HostedViewHarness(size: AgentCommandScopeHostedTests.windowSize) {
      VStack {
        PermissionView(request: permission, session: session.model)
        ElicitationView(request: elicitation, owner: session.model)
      }
      .cancelCommand { hostCancels.count += 1 }
      .commandScope(segment: SingleLineFieldChecks.hostSegment)
      .commandKeyRouting()
      .commandSystem(system)
      .transaction { $0.disablesAnimations = true }
    }
    defer { harness.close() }
    harness.render()
    let host = SingleLineFieldChecks.hostPath

    let ranHostCancel = system.registry.perform(.cancel, at: host)
    harness.render()

    #expect(ranHostCancel)
    #expect(hostCancels.count == 1)
    #expect(!system.registry.availability(of: .submitElicitation, at: host).isAvailable)
    #expect(system.registry.roleBinding(for: .defaultAction, at: host) == nil)
    #expect(session.model.pendingPermissions.count == 1)
    #expect(session.model.pendingElicitations.count == 1)
  }

  // MARK: - Context menu

  /// A production change that fails this test: the scope of an elicitation
  /// card shows no row in its context menu.
  @Test func theContextMenuOfAnElicitationCardShowsItsCommands() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session, system: system)
    defer { harness.close() }
    let pending = try await Self.receiveElicitation(Self.completeParams, in: session, rendering: harness)
    let card = AgentCommandScopeHostedTests.path(of: AgentScopeKind.elicitation(pending.id), in: session.model)

    let ids = system.registry.contextMenuMirror(at: card, unavailable: .agentItem).map(\.id)

    #expect(ids == [.submitElicitation, .declineElicitation])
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

  /// A production change that fails this test: Submit Answer claims Return
  /// while the form is not complete, so Return stops at the card and the
  /// default action of the enclosing scope does not run.
  @Test func returnOnAnIncompleteElicitationRunsTheDefaultActionOfTheHost() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let hostDefault = HostDefaultActionCount()
    let harness = Self.mount(session, system: system, hostDefault: hostDefault)
    defer { harness.close() }
    let pending = try await Self.receiveElicitation(
      ElicitationFieldErrorsHostedTests.requiredNameParams, in: session, rendering: harness)
    try Self.focusCard(AgentScopeKind.elicitation(pending.id), of: session, system: system, in: harness)

    try harness.sendKey(.return)
    harness.render()

    #expect(hostDefault.count == 1)
    #expect(session.model.pendingElicitations.map(\.id) == [pending.id])
    #expect(session.agent.response(to: Double(Self.requestID)) == nil)
  }

  /// A production change that fails this test: the card binds Submit Answer
  /// with no default action role, or at a path above its own scope, so the
  /// role is not offered at the scope of the card, or an enclosing scope
  /// gets it.
  @Test func theDefaultActionIsOfferedAtTheCardAndNotAboveIt() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session, system: system)
    defer { harness.close() }
    let pending = try await Self.receiveElicitation(Self.completeParams, in: session, rendering: harness)
    let card = AgentCommandScopeHostedTests.path(of: AgentScopeKind.elicitation(pending.id), in: session.model)

    let binding = try #require(system.registry.roleBinding(for: .defaultAction, at: card))

    guard case .offers = binding.policy else {
      Issue.record("The default action claims the role at the card: \(binding.policy)")
      return
    }
    for count in 1..<card.segments.count {
      let above = FocusPath(Array(card.segments.prefix(count)))
      #expect(system.registry.roleBinding(for: .defaultAction, at: above) == nil, "\(above)")
    }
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

  /// A production change that fails this test: Return in a one-line field
  /// of the deck runs both Commit Edit of the field and Submit Answer of the
  /// card, so the agent gets two answers, or none.
  @Test func returnInAOneLineFieldSubmitsTheFormOnce() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session, system: system)
    defer { harness.close() }
    _ = try await Self.receiveElicitation(
      ElicitationFieldErrorsHostedTests.requiredNameParams, in: session, rendering: harness)
    _ = try Self.focusField("name", typing: Self.name, in: harness)

    try harness.sendKey(.return)
    harness.render()

    let result = try await session.resultOfAnsweredElicitation(ofRequest: Self.requestID)
    #expect(result == (try JSONValue(json: #"{"action": "accept", "content": {"name": "\#(Self.name)"}}"#)))
    #expect(Self.responses(in: session).count == 1)
  }

  /// Return in a multi-line answer of a complete form, with the Session menu
  /// of the command system in the menu bar of the application, built at the
  /// focused path of the window, as `EditorMenuCommands` builds it. The key
  /// press goes through the application, as a real key press does, so the
  /// menu bar sees it before the text view.
  ///
  /// A production change that fails this test: the menu bar takes Return
  /// before the text view, so Return in the answer submits the form, or the
  /// Submit Answer row shows Return inside the answer field.
  @Test func returnInAMultiLineAnswerWithTheMenuBarInsertsANewLine() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let focus = FocusedPathProbe()
    let harness = Self.mount(session, system: system, focus: focus)
    defer { harness.close() }
    let pending = try await Self.receiveElicitation(Self.noteParams, in: session, rendering: harness)
    let textView = try Self.focusField("note", in: harness)
    try #require(textView.string == Self.note)
    let focusedPath = try #require(focus.path)
    let mirror = NSMenuMirror(system: system, menuPath: .session) { focusedPath }
    let sessionMenu = NSMenu(title: MenuPath.session.rawValue)
    sessionMenu.delegate = mirror
    mirror.menuNeedsUpdate(sessionMenu)
    let submitItem = try #require(sessionMenu.items.first { $0.title == "Submit Answer" })
    // With the caret in the multi-line answer, the focused path of the
    // window (`@FocusedValue(\.commandPath)`, which the menu bar reads) is
    // the path of the card, not the scope of the editor where Return is
    // Insert New Line. So the key walk of the row resolves Return to the
    // default action of the card, and the row shows Return, while Return in
    // the text view makes a new line. When the focused path of the window
    // reaches the scope of the editor, this known issue does not occur and
    // the test fails: then remove `withKnownIssue`. EditorKit card ^5ve8yv5
    // ("a focused EditorView / SingleLineField reports its own editor scope
    // as the window's focused path") removes this known issue.
    withKnownIssue("The focused path of the window stops at the card, not at the editor") {
      #expect(submitItem.keyEquivalent.isEmpty, "focused path: \(focusedPath)")
    }
    let mainMenu = NSMenu(title: "Main")
    let sessionItem = NSMenuItem(title: MenuPath.session.rawValue, action: nil, keyEquivalent: "")
    sessionItem.submenu = sessionMenu
    mainMenu.addItem(sessionItem)
    let savedMenu = NSApplication.shared.mainMenu
    NSApplication.shared.mainMenu = mainMenu
    defer { NSApplication.shared.mainMenu = savedMenu }

    try harness.sendKey(.return)

    #expect(textView.string.contains("\n"))
    #expect(session.model.pendingElicitations.map(\.id) == [pending.id])
    #expect(Self.responses(in: session).isEmpty)
    withExtendedLifetime(mirror) {}
  }
}

/// The count of the runs of the Cancel of a host scope.
@MainActor final class HostCancelCount {
  /// The number of runs.
  var count = 0
}

/// The count of the runs of the default action of a host scope.
@MainActor final class HostDefaultActionCount {
  /// The id of the default action of the host.
  static let id = CommandID("test.hostDefaultAction")

  /// The number of runs.
  var count = 0
}

/// The focused path of a window, as the menu bar reads it.
@MainActor final class FocusedPathProbe {
  /// The path of the focused command scope, or `nil` when no scope has the
  /// focus.
  var path: FocusPath?

  /// Keeps the newest focused path.
  ///
  /// - Parameter path: The focused path, or `nil`.
  func record(_ path: FocusPath?) {
    self.path = path
  }
}

/// A view with no size that writes the focused path of its window
/// (`@FocusedValue(\.commandPath)`) to its probe.
private struct FocusedPathReader: View {
  /// The probe that gets the path.
  let probe: FocusedPathProbe

  /// The path of the focused command scope of the window.
  @FocusedValue(\.commandPath) private var focusedPath

  var body: some View {
    let _ = probe.record(focusedPath)
    Color.clear.frame(width: 0, height: 0).accessibilityHidden(true)
  }
}
