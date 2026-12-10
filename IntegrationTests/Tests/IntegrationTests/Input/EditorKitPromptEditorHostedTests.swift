import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsTestSupport
import EditorCommandsUI
import EditorTestSupport
import Foundation
import FoundationModelsACP
import SwiftUI
import Testing

@testable import AgentViewKit

/// A thread view of a scripted session whose composer is in a command scope
/// of the host, as Testudo puts it (`composerCommandScope()`). The editor of
/// the composer is then in the scope of the host, and the composer registers
/// its commands there.
struct ComposerHostScopeThreadHost: View {
  /// The segment of the scope of the host around the composer.
  static let hostSegment = FocusSegment(kind: "composer")

  /// The scripted session of the thread.
  let session: ScriptedSession

  /// The text of the composer.
  let composer: PromptInputHostedTestModel

  var body: some View {
    AgentThreadView(session: session.model, connection: session.connection) {
      PromptInputHost(model: composer)
        .commandScope(segment: Self.hostSegment)
    }
  }
}

/// A thread view of a scripted session with a composer whose host sends each
/// prompt through a submit hook, as Testudo does.
struct ComposerHookThreadHost: View {
  /// The scripted session of the thread.
  let session: ScriptedSession

  /// The text of the composer.
  let composer: PromptInputHostedTestModel

  var body: some View {
    AgentThreadView(session: session.model, connection: session.connection) {
      PromptInputHost(model: composer)
        .onComposerSubmit { _ in .send }
    }
  }
}

@Suite(.serialized, .hostedSerially) @MainActor struct EditorKitPromptEditorHostedTests {
  /// The text that the tests type.
  static let message = "Hello"

  /// The id of `nav.drillOut` of EditorKit, for the stand-in of a test.
  static let drillOutID: CommandID = "nav.drillOut"

  /// The first prompt of the hooked send test, which the test sends.
  static let firstDraft = "first"

  /// The second prompt of the hooked send test, which the test cancels.
  static let secondDraft = "second"

  /// The size of a window that shows the composer and the completion list
  /// above it.
  static let composerSize = CGSize(width: 480, height: 400)

  /// An `available_commands_update` with two commands.
  static let commandsUpdate = #"""
    {"sessionUpdate": "available_commands_update", "availableCommands": [
      {"type": "command", "name": "compact", "description": "Compact the thread",
       "input": {"type": "text", "hint": "instructions"}},
      {"type": "command", "name": "plan", "description": "Make a plan"}]}
    """#

  /// Mounts a composer with the EditorKit editor over the session model of a
  /// scripted session, and focuses the editor.
  ///
  /// - Parameters:
  ///   - model: The text model.
  ///   - session: The scripted session.
  ///   - fileRoot: The file root, or `nil`.
  /// - Returns: The harness.
  /// - Throws: An error when the editor cannot get the focus.
  static func mount(
    _ model: PromptInputHostedTestModel, session: ScriptedSession, fileRoot: URL? = nil
  ) throws -> HostedViewHarness<some View> {
    let harness = HostedViewHarness(size: composerSize) {
      PromptInputHost(model: model, fileRoot: fileRoot)
        .environment(\.sessionModel, session.model)
    }
    harness.render()
    try #require(harness.focusFirstEditableTextView())
    return harness
  }

  /// Sends the running state of the agent, waits until the session model
  /// has the running state, and then renders the composer.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - harness: The harness that shows the composer.
  /// - Throws: The error of the transport.
  static func startRunning(_ session: ScriptedSession, in harness: HostedViewHarness<some View>)
    async throws
  {
    let model = session.model
    try await session.sendUpdate(ScriptedSession.runningState)
    await harness.renderAfter {
      if case .running = model.agentState { true } else { false }
    }
  }

  /// Sends a key-down event of `key` straight to the text view of the editor,
  /// as AppKit does after SwiftUI lets the press go.
  ///
  /// - Parameters:
  ///   - key: The key to send.
  ///   - modifiers: The modifier keys to hold.
  ///   - harness: The harness that shows the editor.
  /// - Throws: An error when the harness finds no editable text view.
  static func press(
    _ key: KeyEquivalent, modifiers: EventModifiers = [], in harness: HostedViewHarness<some View>
  ) throws {
    let editor = try #require(harness.firstEditableTextView(of: NSTextView.self))
    try harness.sendKeyDown(key, modifiers: modifiers, to: editor)
  }

  /// Sends a Return key-down event straight to the text view of the editor,
  /// as AppKit does after SwiftUI lets the press go.
  ///
  /// - Parameters:
  ///   - modifiers: The modifier keys to hold.
  ///   - harness: The harness that shows the editor.
  /// - Throws: An error when the harness finds no editable text view.
  static func pressReturn(
    modifiers: EventModifiers = [], in harness: HostedViewHarness<some View>
  ) throws {
    try press(.return, modifiers: modifiers, in: harness)
  }

  // MARK: - Mount

  @Test func theEditorMountsInTheComposerSlot() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = PromptInputHostedTestModel()
    let harness = try Self.mount(model, session: session)
    defer { harness.close() }

    #expect(harness.element(identifier: EditorKitPromptEditor.identifier) != nil)
    #expect(harness.firstEditableTextView() != nil)
    #expect(harness.element(identifier: DefaultPromptAccessory.submitIdentifier) != nil)
  }

  /// The text view that takes typing carries the placeholder of the composer
  /// as its accessibility label, so VoiceOver names the element that has the
  /// focus.
  @Test func theTextViewOfTheEditorCarriesThePlaceholderAsItsLabel() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let harness = try Self.mount(PromptInputHostedTestModel(), session: session)
    defer { harness.close() }

    let placeholder = PromptInputView<EditorKitPromptEditor, DefaultPromptAccessory>.placeholder
    #expect(harness.element(identifier: EditorKitPromptEditor.identifier)?.label == placeholder)
  }

  // MARK: - Keys

  @Test func returnSendsTheTextAndClearsTheEditor() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = PromptInputHostedTestModel()
    let harness = try Self.mount(model, session: session)
    defer { harness.close() }

    try await ComposerHarness.typePrompt(Self.message, in: harness) { model.plainText }
    try Self.pressReturn(in: harness)
    // The composer calls the host closure in the same step as it starts the
    // prompt task, so a key that sent nothing stops the test here.
    try #require(model.submitCount == 1)
    await ObservationWait.until(within: BoundedWait.defaultBound) { !session.promptTexts.isEmpty }

    #expect(session.promptTexts == [Self.message])
    #expect(model.plainText.isEmpty)
    #expect(model.submitCount == 1)
    let editor = try #require(harness.firstEditableTextView(of: NSTextView.self))
    harness.render()
    #expect(editor.string.isEmpty)
  }

  /// The modifier keys of the Return chords that insert a new line in the
  /// CUA keymap: Insert New Line (`edit.insertNewline`) of a multi-line
  /// editor. It is not isolated to the main actor, because a
  /// `@Test(arguments:)` list reads it.
  nonisolated static let newLineModifiers: [EventModifiers] = [.shift, .option, .control]

  /// Command-Return in the editor while no turn runs goes on to Send
  /// Message, the default action of the composer: Send Now is not
  /// available then.
  ///
  /// A production change that fails this test: Command-Return sends
  /// nothing while no turn runs.
  @Test func commandReturnSendsTheTextWhileNoTurnRuns() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = PromptInputHostedTestModel()
    let harness = try Self.mount(model, session: session)
    defer { harness.close() }

    try await ComposerHarness.typePrompt(Self.message, in: harness) { model.plainText }
    try Self.pressReturn(modifiers: .command, in: harness)
    try #require(model.submitCount == 1)
    await ObservationWait.until(within: BoundedWait.defaultBound) { !session.promptTexts.isEmpty }

    #expect(session.promptTexts == [Self.message])
    #expect(model.plainText.isEmpty)
  }

  /// Shift-Return, Option-Return and Control-Return are Insert New Line of
  /// the keymap: each one inserts a new line and sends nothing.
  @Test(arguments: newLineModifiers)
  func aNewLineReturnInsertsANewlineAndDoesNotSend(modifiers: EventModifiers) async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = PromptInputHostedTestModel()
    let harness = try Self.mount(model, session: session)
    defer { harness.close() }

    try await ComposerHarness.typePrompt(Self.message, in: harness) { model.plainText }
    try Self.pressReturn(modifiers: modifiers, in: harness)
    try harness.requireTextViewShows(Self.message + "\n")
    await ObservationWait.until(within: BoundedWait.defaultBound) {
      model.plainText == Self.message + "\n"
    }

    #expect(session.promptTexts.isEmpty)
    #expect(model.plainText == Self.message + "\n")
  }

  /// Command-Return in the editor is Send Now while a turn runs.
  @Test func commandReturnSendsTheTextWhileTheTurnRuns() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = PromptInputHostedTestModel()
    let harness = try Self.mount(model, session: session)
    defer { harness.close() }
    try await Self.startRunning(session, in: harness)

    try await ComposerHarness.typePrompt(Self.message, in: harness) { model.plainText }
    try Self.pressReturn(modifiers: .command, in: harness)
    try #require(model.submitCount == 1)
    await ObservationWait.until(within: BoundedWait.defaultBound) { !session.promptTexts.isEmpty }

    #expect(session.promptTexts == [Self.message])
    #expect(model.plainText.isEmpty)
    #expect(model.submitCount == 1)
  }

  /// Mounts a thread of `session` whose composer shows `composer`, with
  /// `starts` as the report of the requests that the commands start, starts
  /// the turn, types the message and requires the focus in the editor.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - composer: The text of the composer.
  ///   - starts: The report of the requests that the commands start.
  ///   - inHostScope: Whether the composer is in a command scope of the host.
  ///   - hasNavCommands: Whether the window has the `nav.*` commands of
  ///     EditorKit, as the window of a host has.
  /// - Returns: The mounted thread.
  /// - Throws: The error of the transport, or an error when the editor does
  ///   not get the focus.
  static func mountRunningThread(
    _ session: ScriptedSession, composer: PromptInputHostedTestModel, starts: ReportRecorder<String>,
    inHostScope: Bool = false, hasNavCommands: Bool = true
  ) async throws -> MountedThread<some View> {
    let thread = try ComposerHarness.mountThread(of: session.model) {
      Group {
        if inHostScope {
          ComposerHostScopeThreadHost(session: session, composer: composer)
        } else {
          ComposerUndoThreadHost(session: session, composer: composer)
        }
      }
      .environment(\.sessionModel, session.model)
      .environment(\.requestStartReport, starts.report)
    }
    // The window of a host has the `nav.*` commands of EditorKit, so Leave
    // Composer runs the drill-out there.
    if hasNavCommands {
      registerNavCommands(
        controller: NavModeController(system: thread.system), layer: thread.path,
        into: &thread.system.registry)
    }
    try await Self.startRunning(session, in: thread.harness)
    try await ComposerHarness.typePrompt(Self.message, in: thread.harness) { composer.plainText }
    let editor = try #require(thread.harness.firstEditableTextView(of: NSTextView.self))
    try #require(thread.harness.window.firstResponder === editor)
    return thread
  }

  /// Command-Period in the editor is Stop: it starts the cancel of the
  /// running turn, and the draft stays.
  ///
  /// A production change that fails this test: the composer binds no Stop
  /// to Command-Period, or Stop clears the draft.
  @Test func commandPeriodInTheEditorStopsTheRunningTurnAndKeepsTheDraft() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let composer = PromptInputHostedTestModel()
    let starts = ReportRecorder<String>()
    let thread = try await Self.mountRunningThread(session, composer: composer, starts: starts)
    defer { thread.harness.close() }

    try Self.press(".", modifiers: .command, in: thread.harness)

    // Stop starts the cancel in the same step as the key.
    #expect(starts.values == [ScriptedSession.cancelMethod])
    #expect(composer.plainText == Self.message)
  }

  /// Esc in the editor is Leave Composer, the Esc of a text input, not Stop
  /// (D137 (d)): while a turn runs, it starts no cancel, and the draft stays.
  ///
  /// A production change that fails this test: Esc in the composer runs
  /// Stop again.
  @Test func escapeInTheEditorDoesNotStopTheRunningTurn() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let composer = PromptInputHostedTestModel()
    let starts = ReportRecorder<String>()
    let thread = try await Self.mountRunningThread(session, composer: composer, starts: starts)
    defer { thread.harness.close() }

    try thread.harness.sendKey(.escape)

    // A Stop would start the cancel in the same step as the key.
    #expect(starts.values.isEmpty)
    #expect(composer.plainText == Self.message)
    // The drill-out took Esc: the editor left the focus.
    let editor = try #require(thread.harness.firstEditableTextView(of: NSTextView.self))
    #expect(thread.harness.window.firstResponder !== editor)
  }

  /// With no `nav.drillOut` in the window, Esc in the editor is still Leave
  /// Composer: the editor gives up the focus itself, the draft stays, and
  /// Esc does not go on to Stop.
  ///
  /// A production change that fails this test: Esc in the composer goes on
  /// to Stop when no drill-out takes it.
  @Test func escapeInTheEditorWithNoNavCommandsLeavesTheComposerAndDoesNotStop() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let composer = PromptInputHostedTestModel()
    let starts = ReportRecorder<String>()
    let thread = try await Self.mountRunningThread(
      session, composer: composer, starts: starts, hasNavCommands: false)
    defer { thread.harness.close() }

    try thread.harness.sendKey(.escape)

    // A Stop would start the cancel in the same step as the key.
    #expect(starts.values.isEmpty)
    #expect(composer.plainText == Self.message)
    let editor = try #require(thread.harness.firstEditableTextView(of: NSTextView.self))
    #expect(thread.harness.window.firstResponder !== editor)
  }

  /// In a command scope of the host around the composer, as Testudo puts
  /// it, Esc in the editor is not Stop either.
  ///
  /// A production change that fails this test: the Esc binding of the
  /// composer skips the editor in the scope of a host.
  @Test func escapeInTheEditorInAHostScopeDoesNotStopTheRunningTurn() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let composer = PromptInputHostedTestModel()
    let starts = ReportRecorder<String>()
    let thread = try await Self.mountRunningThread(
      session, composer: composer, starts: starts, inHostScope: true)
    defer { thread.harness.close() }

    try thread.harness.sendKey(.escape)

    #expect(starts.values.isEmpty)
    #expect(composer.plainText == Self.message)
    // The drill-out took Esc: the editor left the focus.
    let editor = try #require(thread.harness.firstEditableTextView(of: NSTextView.self))
    #expect(thread.harness.window.firstResponder !== editor)
  }

  /// Return in the editor in a command scope of the host runs Send
  /// Message, the default action of the composer there.
  ///
  /// A production change that fails this test: the composer registers its
  /// default action only at a scope of its own.
  @Test func returnInTheEditorInAHostScopeSendsTheText() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let composer = PromptInputHostedTestModel()
    let starts = ReportRecorder<String>()
    let thread = try await Self.mountRunningThread(
      session, composer: composer, starts: starts, inHostScope: true)
    defer { thread.harness.close() }

    try Self.pressReturn(in: thread.harness)
    // The composer calls the host closure in the same step as it starts the
    // prompt task, so a key that sent nothing stops the test here.
    try #require(composer.submitCount == 1)
    await ObservationWait.until(within: BoundedWait.defaultBound) { !session.promptTexts.isEmpty }

    #expect(session.promptTexts == [Self.message])
  }

  /// Esc in the editor is Leave Composer, which runs `nav.drillOut` of the
  /// window. The draft stays, and no cancel goes to the agent. The test
  /// window has no `nav.drillOut` of a host, so the test registers a
  /// stand-in that records its runs at the scope of the thread, where Leave
  /// Composer finds it.
  @Test func escapeWithNothingToCancelGoesOnToTheDrillOutAndKeepsTheDraft() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let composer = PromptInputHostedTestModel()
    let thread = try ComposerWindowUndoHostedTests.mount(session, composer: composer)
    defer { thread.harness.close() }
    let drillOuts = CommandRunLog()
    thread.system.registry.register(.makeRecording(id: Self.drillOutID, log: drillOuts), at: thread.path)
    try await ComposerHarness.typePrompt(Self.message, in: thread.harness) { composer.plainText }
    let editor = try #require(thread.harness.firstEditableTextView(of: NSTextView.self))
    try #require(thread.harness.window.firstResponder === editor)

    try thread.harness.sendKey(.escape)

    #expect(drillOuts.runs.map(\.id) == [Self.drillOutID])
    #expect(composer.plainText == Self.message)
    #expect(editor.string == Self.message)
    #expect(session.agent.messages(method: ScriptedSession.cancelMethod).isEmpty)
  }

  /// With no work to cancel, one Esc runs the `nav.drillOut` of EditorKit
  /// and leaves the composer: the editor loses the first responder, and the
  /// focused path is out of the scope of the composer. The draft stays.
  ///
  /// A production change that fails this test: one Esc does not leave the
  /// composer.
  ///
  /// The focused path of the editor is the `editor` scope in the scope of the
  /// composer. A key that the edit rows do not take walks on from the scope
  /// of the composer (EditorKit 702891ff, ^n76fx3c), so the drill-out runs
  /// at the path of the composer and leaves it.
  @Test func oneEscapeWithNothingToCancelLeavesTheComposer() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let composer = PromptInputHostedTestModel()
    let thread = try ComposerWindowUndoHostedTests.mount(session, composer: composer)
    defer { thread.harness.close() }
    registerNavCommands(
      controller: NavModeController(system: thread.system), layer: thread.path,
      into: &thread.system.registry)
    try await ComposerHarness.typePrompt(Self.message, in: thread.harness) { composer.plainText }
    let editor = try #require(thread.harness.firstEditableTextView(of: NSTextView.self))
    try #require(thread.harness.window.firstResponder === editor)

    try thread.harness.sendKey(.escape)
    thread.harness.render()

    let focused = thread.system.geometry.focusedPath(in: thread.harness.window)
    #expect(thread.harness.window.firstResponder !== editor, "focused path: \(String(describing: focused))")
    #expect(
      focused.map { !$0.segments.contains { $0.id == EditorKitPromptEditor.identifier } } ?? true,
      "focused path: \(String(describing: focused))")
    #expect(composer.plainText == Self.message)
    #expect(session.agent.messages(method: ScriptedSession.cancelMethod).isEmpty)
  }

  /// A send through the submit hook of a host, as Testudo sends, ends an
  /// edit of the editor with Return. Esc after the next typing keeps the
  /// new draft: it never puts back the sent prompt.
  @Test func escapeAfterAHookedSendKeepsTheNewDraftAndNeverTheSentPrompt() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let composer = PromptInputHostedTestModel()
    let thread = try ComposerHarness.mountThread(of: session.model) {
      ComposerHookThreadHost(session: session, composer: composer)
        .environment(\.sessionModel, session.model)
    }
    defer { thread.harness.close() }
    try await ComposerHarness.typePrompt(Self.firstDraft, in: thread.harness) { composer.plainText }
    try Self.pressReturn(in: thread.harness)
    await thread.harness.renderAfter { composer.plainText.isEmpty && !session.promptTexts.isEmpty }
    try #require(session.promptTexts == [Self.firstDraft])
    try #require(composer.plainText.isEmpty)
    try await ComposerHarness.typePrompt(Self.secondDraft, in: thread.harness) { composer.plainText }
    let editor = try #require(thread.harness.firstEditableTextView(of: NSTextView.self))
    try #require(thread.harness.window.firstResponder === editor)

    try thread.harness.sendKey(.escape)

    #expect(composer.plainText == Self.secondDraft)
    #expect(editor.string == Self.secondDraft)
    #expect(session.promptTexts == [Self.firstDraft])
  }

  /// A production change that fails this test: a focus loss of the editor
  /// (the `.focusLoss` commit of the draft) sends the prompt, or clears or
  /// changes the draft. The Return at the end shows that the count of sends
  /// is live.
  @Test func aFocusLossSendsNothingAndKeepsTheDraft() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = PromptInputHostedTestModel()
    let harness = try Self.mount(model, session: session)
    defer { harness.close() }
    try await ComposerHarness.typePrompt(Self.message, in: harness) { model.plainText }
    let editor = try #require(harness.firstEditableTextView(of: NSTextView.self))
    try #require(harness.window.firstResponder === editor)

    try #require(harness.window.makeFirstResponder(nil))
    harness.render()

    #expect(model.submitCount == 0)
    #expect(model.plainText == Self.message)
    #expect(editor.string == Self.message)
    try #require(harness.window.makeFirstResponder(editor))
    try Self.pressReturn(in: harness)
    #expect(model.submitCount == 1)
  }

  // MARK: - Slash commands
  //
  // The completion tests below call the completion engine that the editor
  // composes (`PromptEditorSession.engine(commands:root:routes:)`), and await its
  // query directly. In the hosted editor, the query waits for the debounce of
  // EditorKit on a clock, off the main actor, and no model value that these
  // tests observe holds the rows. EditorKit ^c3ya9ed can give an injectable
  // debounce clock. The hosted check that needs no debounce wait is
  // `SlashCommandSessionModelTests.afterAnEmptyCommandsUpdateASlashShowsTheNoCommandsNote`.
  // `ComposerEditorMenuHostedTests` holds the session of the editor, and waits
  // on its model for the rows. Those tests cover the draw of the list, and the
  // path that gives Down and Return to the open list before the submit.

  /// The engine of the editor lists the commands that the agent reported for
  /// a slash, filters them by the text after the slash, and an accept
  /// inserts the command and closes the list. See ^c3ya9ed above.
  @Test func theEditorEngineListsTheReportedCommandsForASlashAndAcceptsOne() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    try await session.sendUpdate(Self.commandsUpdate)
    let model = session.model
    await ObservationWait.until(within: BoundedWait.defaultBound) { model.availableCommands != nil }
    let commands = model.availableCommands

    let all = await CompletionFixture.editor("/", commands: commands, root: nil).query()
    #expect(Set(all) == ["/compact", "/plan"])

    let fixture = CompletionFixture.editor("/co", commands: commands, root: nil)
    #expect(await fixture.query() == ["/compact"])
    #expect(fixture.accept("/compact"))

    #expect(fixture.text == "/compact ")
    #expect(
      !EditorKitPromptEditor.isTrigger("/compact ", reportsCommands: true, hasAtSource: false))
    #expect(session.promptTexts.isEmpty)
  }

  // MARK: - File references

  /// The engine of the editor lists the files for an at sign, directories
  /// first; the accepted file becomes a link in the prompt text, and the
  /// prompt sends it as a resource link. See ^c3ya9ed above.
  @Test func theEditorEngineListsTheFilesForAnAtSignAndTheAcceptedFileGoesOutAsAResourceLink()
    async throws
  {
    let root = try TemporaryFileRoot(files: ["notes.txt", "src/main.swift"])

    let all = await CompletionFixture.editor("@", commands: nil, root: root.url).query()
    #expect(all == ["src/", "notes.txt"])

    let fixture = CompletionFixture.editor("@n", commands: nil, root: root.url)
    #expect(await fixture.query() == ["notes.txt"])
    #expect(fixture.accept("notes.txt"))
    #expect(fixture.text == "@notes.txt ")

    let file = root.url.appending(path: "notes.txt")
    let accepted = try #require(
      EditorKitPromptEditor.acceptedFile(before: Substring(fixture.text), root: root.url))
    let text = EditorKitPromptEditor.attributedText(
      fixture.text, references: [accepted], root: root.url)
    #expect(String(text.characters) == "@notes.txt ")
    #expect(text.runs.compactMap(\.link) == [file])

    let urls = PromptInputView<EditorKitPromptEditor, DefaultPromptAccessory>.attachmentURLs(
      [], in: text)
    let blocks = PromptContent.makeBlocks(
      for: UserInput(text: fixture.text, attachments: urls), accepting: nil)
    #expect(blocks.map(ContentBlockWireType.wireType(of:)) == ["text", "resource_link"])
    let link: String? = if case .resourceLink(let link) = blocks.last { link.uri } else { nil }
    #expect(link == file.absoluteString)
  }

  /// The editor reads the file links of a prompt text that it takes, such as
  /// a restored draft, back into its file references. The next keystroke
  /// then gives the text back to the prompt with the same link, so the file
  /// still goes out as an attachment.
  @Test func aLinkedFileOfARestoredDraftKeepsItsLinkAfterTheNextKeystroke() async throws {
    let root = try TemporaryFileRoot(files: ["notes.txt"])
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let draft = "@notes.txt "
    let file = root.url.appending(path: "notes.txt")
    let model = PromptInputHostedTestModel()
    model.text = EditorKitPromptEditor.attributedText(
      draft, references: ["notes.txt"], root: root.url)
    try #require(model.text.runs.compactMap(\.link) == [file])
    let harness = try Self.mount(model, session: session, fileRoot: root.url)
    defer { harness.close() }

    // The text view draws the linked file as a chip, so the plain text of the
    // prompt, not the string of the text view, holds the file path.
    harness.type(Self.message)
    await ObservationWait.until(within: BoundedWait.defaultBound) {
      model.plainText == draft + Self.message
    }

    #expect(model.text.runs.compactMap(\.link) == [file])
  }

  /// The references of a prompt text are the paths, relative to the root, of
  /// its file links. A link out of the root is no reference.
  @Test func theReferencesOfAPromptTextAreThePathsOfItsFileLinksUnderTheRoot() throws {
    let root = try TemporaryFileRoot(files: ["notes.txt", "src/main.swift"])
    var text = EditorKitPromptEditor.attributedText(
      "@notes.txt @src/main.swift @other.txt ", references: ["notes.txt", "src/main.swift"],
      root: root.url)
    let other = try #require(text.range(of: "@other.txt"))
    text[other].link = URL(filePath: "/elsewhere/other.txt")

    let references = EditorKitPromptEditor.references(in: text, root: root.url)

    #expect(references == ["notes.txt", "src/main.swift"])
    #expect(EditorKitPromptEditor.references(in: text, root: nil).isEmpty)
  }

  /// An accepted directory stays a trigger, and the engine of the editor then
  /// lists the entries of the directory. See ^c3ya9ed above.
  @Test func theEditorEngineListsTheEntriesOfAnAcceptedDirectory() async throws {
    let root = try TemporaryFileRoot(files: ["src/main.swift"])
    let fixture = CompletionFixture.editor("@s", commands: nil, root: root.url)

    #expect(await fixture.query() == ["src/"])
    #expect(fixture.accept("src/"))
    #expect(fixture.text == "@src/")
    #expect(EditorKitPromptEditor.isTrigger("@src/", reportsCommands: false, hasAtSource: true))

    #expect(await fixture.query() == ["main.swift"])
  }

  /// Without a file root, an at sign is no trigger, and the engine of the
  /// editor lists nothing for it. See ^c3ya9ed above.
  @Test func withoutAFileRootTheEditorEngineListsNothingForAnAtSign() async {
    #expect(!EditorKitPromptEditor.isTrigger("@", reportsCommands: false, hasAtSource: false))
    #expect(await CompletionFixture.editor("@", commands: nil, root: nil).query().isEmpty)
  }
}
