@testable import AgentViewKit
import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

/// Tests for the commands of the composer at its own scope, run with no key
/// (task ^vwbnk6s).
///
/// Each test lays out a ``PromptInputView`` in an `NSHostingView` with no
/// window, under a command system of the test, and keeps the hosting view
/// while it reads the registry. With no agent command scope, the composer
/// makes a scope of its own (``AgentScopeKind/composer``) and registers
/// Send Message, Send Now, Stop and Leave Composer there. In a thread, the composer
/// registers them at the scope of its editor. The session is a preview
/// model whose state `apply(_:)` folds at once. A send clears the draft in
/// the same step, and a cancel reports its method in the same step, so no
/// test waits.
@MainActor struct ComposerScopeCommandsTests {
  /// The draft that the tests send.
  static let draft = "Run the tests again."

  /// The running state: a turn runs.
  static let running = StateUpdate.running(RunningStateUpdate())

  /// The text of a composer, which the binding of the composer reads and
  /// writes. It is observable, so a test can wait for a change of the text.
  @Observable final class Draft {
    /// The text.
    var text = AttributedString(ComposerScopeCommandsTests.draft)

    /// The binding of the text.
    @ObservationIgnored var binding: Binding<AttributedString> {
      Binding(get: { self.text }, set: { self.text = $0 })
    }
  }

  /// A composer with no agent command scope, laid out with no window.
  struct Fixture {
    /// The session model of the composer.
    let session: SessionModel
    /// The command system of the composer.
    let system: CommandSystem
    /// The text of the composer.
    let draft: Draft
    /// The record of the requests that the commands start.
    let starts: ReportRecorder<String>
    /// The hosting view, which keeps the composer mounted.
    let hosting: NSView

    /// The path of the own scope of the composer.
    var path: FocusPath {
      FocusPath.root(AgentScopeKind.composerSegment)
    }

    /// Lays out a composer over a preview session in `state`.
    ///
    /// - Parameter state: The state of the session, or `nil` for no state.
    init(state: StateUpdate? = nil) {
      let session = SessionModel.preview(requestSender: PreviewSessionRequestSender())
      if let state {
        session.apply(.stateUpdate(state))
      }
      let system = CommandSystem()
      let draft = Draft()
      let starts = ReportRecorder<String>()
      let hosting = NSHostingView(
        rootView: PromptInputView(text: draft.binding) {}
          .environment(\.sessionModel, session)
          .environment(\.requestStartReport, starts.report)
          .commandSystem(system))
      StyleViewHost.layOut(hosting)
      self.session = session
      self.system = system
      self.draft = draft
      self.starts = starts
      self.hosting = hosting
    }

    /// Runs `verb` through the registry at the own scope of the composer.
    ///
    /// - Parameter verb: The verb.
    /// - Returns: `true` when the command ran.
    func perform(_ verb: AgentCommandVerb) -> Bool {
      system.registry.perform(verb.id, at: path)
    }
  }

  // MARK: - No agent command scope

  @Test(arguments: [AgentCommandVerb.send, .sendNow, .cancel])
  func aComposerWithNoAgentScopeRegistersTheCommandAtItsOwnScope(_ verb: AgentCommandVerb) {
    let fixture = Fixture()

    withExtendedLifetime(fixture.hosting) {
      #expect(fixture.system.registry.definition(for: verb.id, at: fixture.path) != nil)
    }
  }

  @Test func sendMessageAtTheOwnScopeOfTheComposerSendsTheDraft() {
    let fixture = Fixture()

    #expect(fixture.perform(.send))
    #expect(fixture.draft.text.characters.isEmpty)
  }

  @Test func sendNowAtTheOwnScopeOfTheComposerSendsTheDraftWhileATurnRuns() {
    let fixture = Fixture(state: Self.running)

    #expect(fixture.perform(.sendNow))
    #expect(fixture.draft.text.characters.isEmpty)
  }

  @Test func stopAtTheOwnScopeOfTheComposerCancelsTheTurn() {
    let fixture = Fixture(state: Self.running)

    #expect(fixture.perform(.cancel))
    #expect(fixture.starts.values == [ScriptedSession.cancelMethod])
  }

  /// The composer gives its editor the submit action of Send Message, so a
  /// custom editor runs the command too.
  @Test func theSubmitOfTheEditorContextRunsSendMessage() throws {
    let captured = CapturedContext()
    let session = SessionModel.preview(requestSender: PreviewSessionRequestSender())
    let draft = Draft()
    let hosting = NSHostingView(
      rootView: PromptInputView(text: draft.binding, onSubmit: {}) { editorContext in
        let _ = captured.keep(editorContext)
        Color.clear
      }
      .environment(\.sessionModel, session)
      .commandSystem(CommandSystem()))
    StyleViewHost.layOut(hosting)

    try withExtendedLifetime(hosting) {
      try #require(captured.context).onSubmit()
    }

    #expect(draft.text.characters.isEmpty)
  }

  /// The newest context that a custom editor of a composer got.
  final class CapturedContext {
    /// The context, or `nil` before the editor got one.
    var context: PromptEditorContext?

    /// Keeps `context`.
    ///
    /// - Parameter context: The context that the editor got.
    func keep(_ context: PromptEditorContext) {
      self.context = context
    }
  }

  // MARK: - In a scope of the host

  /// The submissions that the submit hook of a host got.
  @MainActor @Observable final class HookRecord {
    /// The text of each submission, in order.
    var texts: [String] = []

    /// Records `submission` and tells the composer to send it, as the hook
    /// of Testudo does.
    ///
    /// - Parameter submission: The submission.
    /// - Returns: ``ComposerSubmitResult/send``.
    func take(_ submission: ComposerSubmission) async -> ComposerSubmitResult {
      texts.append(submission.text)
      return .send
    }
  }

  /// A thread whose composer is in a command scope of the host,
  /// `…/agentThread:<id>/composer`, as Testudo puts it
  /// (`composerCommandScope()`), with the submit hook of the host, laid out
  /// with no window.
  struct HostScopeFixture {
    /// The segment of the scope of the host around the composer.
    static let hostSegment = FocusSegment(kind: "composer")

    /// The command system of the thread.
    let system: CommandSystem
    /// The text of the composer.
    let draft: Draft
    /// The record of the submit hook of the host.
    let hook: HookRecord
    /// The hosting view, which keeps the thread mounted.
    let hosting: NSView
    /// The path of the scope of the host around the composer.
    let composer: FocusPath

    /// Lays out the thread over a new preview session.
    init() {
      let session = SessionModel.preview(requestSender: PreviewSessionRequestSender())
      let system = CommandSystem()
      let draft = Draft()
      let hook = HookRecord()
      let thread = AgentThreadView(session: session) {
        PromptInputView(text: draft.binding) {}
          .onComposerSubmit(hook.take)
          .commandScope(segment: Self.hostSegment)
      }
      let hosting = NSHostingView(
        rootView: thread.commandSystem(system)
          .frame(width: ThreadSlotChainTests.width, height: ThreadSlotChainTests.height))
      StyleViewHost.layOut(hosting)
      self.system = system
      self.draft = draft
      self.hook = hook
      self.hosting = hosting
      composer = FocusPath.root(AgentCommandTarget.segment(for: session)).appending(Self.hostSegment)
    }
  }

  /// In the scope of a host, the composer registers its commands at the
  /// path of that scope, `…/agentThread:<id>/composer`, which the focus
  /// moves of Testudo expect.
  ///
  /// A production change that fails this test: the composer registers its
  /// commands at another path in the scope of the host.
  @Test(arguments: [AgentCommandVerb.send, .sendNow, .cancel])
  func inAHostScopeTheComposerRegistersTheCommandAtThePathOfTheHostScope(_ verb: AgentCommandVerb) {
    let fixture = HostScopeFixture()

    withExtendedLifetime(fixture.hosting) {
      #expect(fixture.system.registry.definition(for: verb.id, at: fixture.composer) != nil)
    }
  }

  /// In the scope of a host, the composer opens no scope of its own inside
  /// it: no `…/composer/agentComposer` and no `…/composer/agentControl:prompt-editor`
  /// (the identifier of ``EditorKitPromptEditor``, spelled out because a test
  /// argument is read off the main actor).
  ///
  /// A production change that fails this test: the composer adds a segment
  /// below the scope of the host, so the focus moves of Testudo miss it.
  @Test(arguments: [AgentScopeKind.composerSegment, AgentScopeKind.control("prompt-editor")])
  func inAHostScopeTheComposerOpensNoScopeOfItsOwn(_ segment: FocusSegment) {
    let fixture = HostScopeFixture()
    let nested = fixture.composer.appending(segment)

    withExtendedLifetime(fixture.hosting) {
      #expect(fixture.system.registry.definitions(at: nested).isEmpty)
    }
  }

  /// Send Message run through the command in the scope of a host gives the
  /// draft to the submit hook of the host one time, as Return did before
  /// the command, and the composer then does what the hook tells: it sends
  /// and clears the draft.
  ///
  /// A production change that fails this test: the command sends the draft
  /// around the hook, or calls the hook two times.
  @Test func sendMessageInAHostScopeGivesTheDraftToTheSubmitHookOfTheHostOneTime() async {
    let fixture = HostScopeFixture()

    let ran = fixture.system.registry.perform(AgentCommandVerb.send.id, at: fixture.composer)
    await ObservationWait.until(within: BoundedWait.defaultBound) { !fixture.hook.texts.isEmpty }
    await ObservationWait.until(within: BoundedWait.defaultBound) { fixture.draft.text.characters.isEmpty }

    withExtendedLifetime(fixture.hosting) {
      #expect(ran)
      #expect(fixture.hook.texts == [Self.draft])
      #expect(fixture.draft.text.characters.isEmpty)
    }
  }

  // MARK: - The Stop button

  /// The newest stop action that the accessory of a composer got.
  final class CapturedStop {
    /// The action, or `nil` before the accessory got one.
    var action: PromptSubmitAction?
  }

  /// An accessory that keeps the stop action of its environment, which the
  /// Stop button of ``DefaultPromptAccessory`` runs.
  struct StopCapture: View {
    /// Where the action goes.
    let captured: CapturedStop

    @Environment(\.promptStopAction) private var stop

    var body: some View {
      let _ = captured.action = stop
      Color.clear
    }
  }

  /// Runs the stop action of the accessory of a composer in a thread of a
  /// running session, with the groups of `groupsOff` turned off.
  ///
  /// - Parameter groupsOff: The groups that the host turns off.
  /// - Returns: The methods of the requests that the run started.
  /// - Throws: An error when the accessory got no stop action.
  static func pressStop(groupsOff: Set<AgentCommandGroup>) throws -> [String] {
    let session = SessionModel.preview(requestSender: PreviewSessionRequestSender())
    session.apply(.stateUpdate(Self.running))
    let starts = ReportRecorder<String>()
    let captured = CapturedStop()
    let draft = Draft()
    let thread = AgentThreadView(session: session) {
      PromptInputView(text: draft.binding, onSubmit: {}) { EditorKitPromptEditor(context: $0) } accessory: {
        StopCapture(captured: captured)
      }
    }
    let hosting = NSHostingView(
      rootView: thread.agentCommandGroups(off: groupsOff)
        .environment(\.requestStartReport, starts.report)
        .commandSystem(CommandSystem())
        .frame(width: ThreadSlotChainTests.width, height: ThreadSlotChainTests.height))
    StyleViewHost.layOut(hosting)
    try withExtendedLifetime(hosting) {
      try #require(captured.action).callAsFunction()
    }
    return starts.values
  }

  /// The Stop button runs Stop (`agent.cancel`), so it cancels the turn.
  @Test func theStopActionOfTheAccessoryRunsStop() throws {
    #expect(try Self.pressStop(groupsOff: []) == [ScriptedSession.cancelMethod])
  }

  /// With the group `control` off, the thread has no Stop, so the Stop
  /// button cannot stop.
  ///
  /// A production change that fails this test: the Stop button cancels the
  /// session directly, around the command.
  @Test func theStopActionOfTheAccessoryDoesNotStopWhileTheHostTurnsTheControlGroupOff() throws {
    #expect(try Self.pressStop(groupsOff: [.control]).isEmpty)
  }

  // MARK: - In a thread

  @Test(arguments: [AgentCommandVerb.send, .sendNow, .cancel])
  func aComposerInAThreadRegistersTheCommandAtTheScopeOfItsEditor(_ verb: AgentCommandVerb) {
    let session = SessionModel.preview(requestSender: PreviewSessionRequestSender())
    let system = CommandSystem()
    let hosting = NSHostingView(
      rootView: AgentThreadView(session: session).commandSystem(system)
        .frame(width: ThreadSlotChainTests.width, height: ThreadSlotChainTests.height))
    StyleViewHost.layOut(hosting)
    let editor = FocusPath.root(AgentCommandTarget.segment(for: session))
      .appending(AgentScopeKind.control(EditorKitPromptEditor.identifier))

    withExtendedLifetime(hosting) {
      #expect(system.registry.definition(for: verb.id, at: editor) != nil)
    }
  }
}
