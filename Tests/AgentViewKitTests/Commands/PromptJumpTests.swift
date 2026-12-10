import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsTestSupport
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACPClient
import Observation
import Testing

@testable import AgentViewKit

/// Tests for the start row and the target of Previous Prompt and Next Prompt
/// (``PromptJump``, card ^by0sx76).
///
/// The jump starts at the focused row on the invocation path. With no row on
/// the path, it starts at the first row in view. From a focused row, the jump
/// gives the focus to the prompt row, as `nav.previousGroup` and
/// `nav.nextGroup` of EditorKit move the focus into the group. No test shows
/// a window.
@MainActor struct PromptJumpTests {
  /// A session of three turns: a prompt, a tool call and a reply in the
  /// first turn, and a prompt and a reply in each other turn. The positions
  /// of the prompts are 0, 3 and 5.
  static func makeSession() -> SessionModel {
    SessionModel.preview(transcript: [
      .user("One?"), .toolCall(title: "Read", kind: .read, status: .completed), .agent("One."),
      .user("Two?"), .agent("Two."),
      .user("Three?"), .agent("Three."),
    ])
  }

  /// The path of the thread scope of `session`.
  static func thread(of session: SessionModel) -> FocusPath {
    .root(AgentCommandTarget.segment(for: session))
  }

  /// The path of the item scope of the row at `position`, in the transcript
  /// scope of the thread.
  static func rowPath(at position: Int, in session: SessionModel) -> FocusPath {
    AgentKeyScope.transcript.path(inThreadAt: thread(of: session))
      .appending(session.transcript[position].itemScopeSegment)
  }

  // MARK: - Start row

  /// A production change that fails this test: the jump does not find the
  /// focused row from the segment of a message on the path.
  @Test func theFocusedRowIsTheMessageOnThePath() throws {
    let session = Self.makeSession()
    let path = Self.rowPath(at: 4, in: session)

    let row = try #require(PromptJump.focusedRow(on: path, in: session.transcript))

    #expect(row.position == 4 && row.path == path)
  }

  /// A production change that fails this test: the jump does not find a
  /// tool call row, whose segment names the `toolCallId` and not the row
  /// key.
  @Test func theFocusedRowIsTheToolCallOnThePath() throws {
    let session = Self.makeSession()
    let path = Self.rowPath(at: 1, in: session)

    let row = try #require(PromptJump.focusedRow(on: path, in: session.transcript))

    #expect(row.position == 1 && row.path == path)
  }

  /// A production change that fails this test: a scope in a row, such as an
  /// attachment chip, is taken as the row, so the jump finds no row.
  @Test func aScopeInARowGivesTheRowThatHoldsIt() throws {
    let session = Self.makeSession()
    let row = Self.rowPath(at: 2, in: session)
    let chip = row.appending(AgentScopeKind.attachment(AttachmentID("chip")))

    let focused = try #require(PromptJump.focusedRow(on: chip, in: session.transcript))

    #expect(focused.position == 2 && focused.path == row)
  }

  /// A production change that fails this test: a path with no row, such as
  /// the path of the composer, gives a focused row.
  @Test func aPathWithNoRowGivesNoFocusedRow() {
    let session = Self.makeSession()
    let composer = Self.thread(of: session).appending(AgentScopeKind.control("prompt-editor"))

    #expect(PromptJump.focusedRow(on: composer, in: session.transcript) == nil)
  }

  /// A production change that fails this test: the segment of a row that is
  /// not in the transcript gives a focused row.
  @Test func aRowThatIsNotInTheTranscriptGivesNoFocusedRow() {
    let session = Self.makeSession()
    let path = AgentKeyScope.transcript.path(inThreadAt: Self.thread(of: session))
      .appending(AgentScopeKind.message(rowKey: "gone"))

    #expect(PromptJump.focusedRow(on: path, in: session.transcript) == nil)
  }

  /// A production change that fails this test: a tool call scope out of the
  /// transcript, such as the detail of an activity timeline, is taken as a
  /// row, so the jump asks for the focus at a path that no scope has.
  @Test func aRowScopeOutOfTheTranscriptIsNoFocusedRow() {
    let session = Self.makeSession()
    let transcript = session.transcript
    let detail = Self.thread(of: session).appending(transcript[1].itemScopeSegment)

    let jump = PromptJump(forward: true, from: detail, visibleRowKeys: [transcript[0].rowKey], in: transcript)

    #expect(PromptJump.focusedRow(on: detail, in: transcript) == nil)
    #expect(jump?.rowKey == transcript[3].rowKey && jump?.focusPath == nil)
  }

  // MARK: - Target

  /// A production change that fails this test: the jump starts at the first
  /// row in view and not at the focused row, or it does not give the focus
  /// to the prompt row.
  @Test func theJumpFromAFocusedRowGoesToThePromptAndFocusesIt() throws {
    let session = Self.makeSession()
    let transcript = session.transcript
    let reply = Self.rowPath(at: 4, in: session)
    let inView = [transcript[6].rowKey]

    let previous = try #require(
      PromptJump(forward: false, from: reply, visibleRowKeys: inView, in: transcript))
    let next = try #require(PromptJump(forward: true, from: reply, visibleRowKeys: inView, in: transcript))

    #expect(previous.rowKey == transcript[3].rowKey && previous.focusPath == Self.rowPath(at: 3, in: session))
    #expect(next.rowKey == transcript[5].rowKey && next.focusPath == Self.rowPath(at: 5, in: session))
  }

  /// A production change that fails this test: with no focused row, the jump
  /// does not start at the first row in view, or it moves the focus.
  @Test func theJumpWithNoFocusedRowStartsAtTheFirstRowInView() throws {
    let session = Self.makeSession()
    let transcript = session.transcript
    let composer = Self.thread(of: session).appending(AgentScopeKind.control("prompt-editor"))
    let inView = [transcript[4].rowKey, transcript[5].rowKey]

    let previous = try #require(
      PromptJump(forward: false, from: composer, visibleRowKeys: inView, in: transcript))

    #expect(previous.rowKey == transcript[3].rowKey && previous.focusPath == nil)
  }

  /// A production change that fails this test: a jump past the first or the
  /// last prompt gives a target, or a backward jump with no start row gives
  /// a target.
  @Test func noPromptInTheDirectionGivesNoJump() {
    let session = Self.makeSession()
    let transcript = session.transcript

    let first = Self.rowPath(at: 0, in: session)
    let last = Self.rowPath(at: 6, in: session)

    #expect(PromptJump(forward: false, from: first, visibleRowKeys: [], in: transcript) == nil)
    #expect(PromptJump(forward: true, from: last, visibleRowKeys: [], in: transcript) == nil)
    #expect(PromptJump(forward: false, from: nil, visibleRowKeys: [], in: transcript) == nil)
    #expect(PromptJump.promptPosition(forward: true, from: nil, in: transcript) == 0)
  }

  // MARK: - Command

  /// The steps of the focus move of a jump, as a test gives them: each wait
  /// stays open until the test ends it, and each move is recorded.
  @MainActor @Observable final class FocusRecorder {
    /// One open wait for a prompt row.
    struct Wait {
      /// The path of the scope of the prompt row.
      let path: FocusPath
      /// Ends the wait: `true` when the row is focusable.
      let end: CheckedContinuation<Bool, Never>
    }

    /// The waits, in order.
    var waits: [Wait] = []

    /// The focused path of the window.
    var focused: FocusPath?

    /// The path of each focus move, in order.
    var moves: [FocusPath] = []

    /// The steps that record into this recorder.
    var mover: PromptJump.FocusMover {
      PromptJump.FocusMover(
        waitUntilFocusable: { path in
          await withCheckedContinuation { self.waits.append(Wait(path: path, end: $0)) }
        },
        focusedPath: { self.focused },
        moveFocus: { path, _ in
          self.moves.append(path)
          self.focused = path
          return true
        })
    }

    /// Waits until `count` waits are open.
    func untilWaits(_ count: Int) async {
      await ObservationWait.until { self.waits.count >= count }
    }
  }

  /// The harness of the command tests: the thread scope with the transcript
  /// scope and the item scope of each row, scroll anchors that record each
  /// scroll target, and the recorder of the focus moves.
  struct Fixture {
    /// The harness fixture.
    let base: AgentCommandsTests.Fixture
    /// The session of the thread.
    let session: SessionModel
    /// The scroll targets of the anchors, in order.
    let targets: ReportRecorder<ScrollAnchorTarget>
    /// The recorder of the focus moves.
    let focus: FocusRecorder

    /// The target of the thread scope.
    var target: AgentCommandTarget { base.target }

    /// Runs the CUA key of the previous or the next group at `path`, as the
    /// key router does at the focused path.
    ///
    /// - Parameters:
    ///   - forward: `true` for the next group key, `false` for the previous.
    ///   - path: The focused path.
    /// - Returns: `true` when a command took the key.
    func pressGroupKey(forward: Bool, at path: FocusPath) throws -> Bool {
      let keys = forward ? StandardChords.nextGroupKeys : StandardChords.previousGroupKeys
      let chord = try #require(keys[.cua])
      return base.system.registry.performKey(chord.asSequence, mode: .cua, at: path)
    }
  }

  /// Makes a command fixture with the rows of ``makeSession()``, the last
  /// row in view, a composer, and the recorder as the focus steps.
  static func makeFixture() -> Fixture {
    let session = makeSession()
    let targets = ReportRecorder<ScrollAnchorTarget>()
    let anchors = ScrollAnchorManager { targets.report($0) }
    anchors.noteVisible(ids: [session.transcript[6].rowKey], distanceFromBottom: 0)
    let focus = FocusRecorder()
    let items = session.transcript.map {
      AgentCommandsTests.Item(segment: $0.itemScopeSegment, subject: $0)
    }
    let base = AgentCommandsTests.makeFixture(session: session, items: items) { target in
      target.anchors = anchors
      target.promptFocusMover = focus.mover
      target.composer = AgentComposerHook(
        owner: ObjectIdentifier(target), canSubmit: { false }, submit: { nil }, load: { _ in },
        focus: { true })
    }
    return Fixture(base: base, session: session, targets: targets, focus: focus)
  }

  /// A production change that fails this test: Option-Up Arrow at a focused
  /// reply row does not reach Previous Prompt with the path of the row, so
  /// the jump starts at the first row in view, or the focus goes to another
  /// path than the prompt row in the transcript.
  @Test func theKeyAtAFocusedRowMovesTheFocusToThePromptRow() async throws {
    let fixture = Self.makeFixture()
    let reply = Self.rowPath(at: 4, in: fixture.session)
    let prompt = Self.rowPath(at: 3, in: fixture.session)
    fixture.focus.focused = reply

    try #require(try fixture.pressGroupKey(forward: false, at: reply))
    await fixture.focus.untilWaits(1)
    fixture.focus.waits[0].end.resume(returning: true)
    let moved = await fixture.target.promptFocus?.value

    #expect(fixture.targets.values == [.item(fixture.session.transcript[3].rowKey)])
    #expect(fixture.focus.waits.map(\.path) == [prompt])
    #expect(moved == true && fixture.focus.moves == [prompt])
  }

  /// A production change that fails this test: the focus move does not
  /// accept a focus that fell to no view. The focused row can leave the lazy
  /// list in the scroll, so the jump moves no focus after a long scroll.
  @Test func aFocusThatFellToNoViewInTheWaitMovesToThePrompt() async throws {
    let fixture = Self.makeFixture()
    let reply = Self.rowPath(at: 4, in: fixture.session)
    fixture.focus.focused = reply

    try #require(try fixture.pressGroupKey(forward: true, at: reply))
    await fixture.focus.untilWaits(1)
    fixture.focus.focused = nil
    fixture.focus.waits[0].end.resume(returning: true)

    #expect(await fixture.target.promptFocus?.value == true)
    #expect(fixture.focus.moves == [Self.rowPath(at: 5, in: fixture.session)])
  }

  /// The focus moves of the user in the wait of a jump: to the composer, and
  /// a `nav.*` move to another row.
  nonisolated static let userMoves: [String] = ["composer", "nav"]

  /// A production change that fails this test: a jump that waits for its
  /// prompt row takes the focus from the user, who moved the focus to the
  /// composer or to another row in the wait.
  @Test(arguments: userMoves)
  func aUserFocusMoveInTheWaitKeepsTheFocusOfTheUser(move: String) async throws {
    let fixture = Self.makeFixture()
    let reply = Self.rowPath(at: 4, in: fixture.session)
    let thread = Self.thread(of: fixture.session)
    let composer = thread.appending(AgentScopeKind.control("editor"))
    let user = move == "nav" ? Self.rowPath(at: 6, in: fixture.session) : composer
    fixture.focus.focused = reply

    try #require(try fixture.pressGroupKey(forward: false, at: reply))
    await fixture.focus.untilWaits(1)
    fixture.focus.focused = user
    fixture.focus.waits[0].end.resume(returning: true)

    #expect(await fixture.target.promptFocus?.value == false)
    #expect(fixture.focus.moves.isEmpty && fixture.focus.focused == user)
  }

  /// A production change that fails this test: Move Focus to Composer or Mention…
  /// in the wait of a jump does not cancel the focus move, so the focus goes
  /// from the composer to the prompt row when the row comes.
  @Test(arguments: [AgentCommandVerb.focusComposer, .insertMention])
  func aComposerVerbInTheWaitCancelsTheFocusMove(verb: AgentCommandVerb) async throws {
    let fixture = Self.makeFixture()
    let reply = Self.rowPath(at: 4, in: fixture.session)
    fixture.focus.focused = reply

    try #require(try fixture.pressGroupKey(forward: false, at: reply))
    await fixture.focus.untilWaits(1)
    let pending = try #require(fixture.target.promptFocus)
    try #require(fixture.base.system.perform(verb.id))
    fixture.focus.waits[0].end.resume(returning: true)

    #expect(await pending.value == false)
    #expect(fixture.focus.moves.isEmpty)
  }

  /// A production change that fails this test: a newer jump does not cancel
  /// the focus move of an older jump, so the older prompt row takes the
  /// focus after the newer one.
  @Test func aNewerJumpCancelsTheFocusMoveOfAnOlderJump() async throws {
    let fixture = Self.makeFixture()
    let reply = Self.rowPath(at: 4, in: fixture.session)
    fixture.focus.focused = reply

    try #require(try fixture.pressGroupKey(forward: false, at: reply))
    await fixture.focus.untilWaits(1)
    let older = try #require(fixture.target.promptFocus)
    try #require(try fixture.pressGroupKey(forward: true, at: reply))
    await fixture.focus.untilWaits(2)
    let newer = try #require(fixture.target.promptFocus)
    fixture.focus.waits[0].end.resume(returning: true)
    fixture.focus.waits[1].end.resume(returning: true)

    #expect(await older.value == false)
    #expect(await newer.value == true)
    #expect(fixture.focus.moves == [Self.rowPath(at: 5, in: fixture.session)])
  }

  /// A production change that fails this test: a prompt row that never
  /// becomes focusable gets a focus move, or the focus leaves the row of the
  /// user.
  @Test func aRowThatNeverMountsMovesNoFocus() async throws {
    let fixture = Self.makeFixture()
    let reply = Self.rowPath(at: 4, in: fixture.session)
    fixture.focus.focused = reply

    try #require(try fixture.pressGroupKey(forward: false, at: reply))
    await fixture.focus.untilWaits(1)
    fixture.focus.waits[0].end.resume(returning: false)

    #expect(await fixture.target.promptFocus?.value == false)
    #expect(fixture.focus.moves.isEmpty && fixture.focus.focused == reply)
  }

  /// A production change that fails this test: with the focus at the thread
  /// scope, the jump does not start at the first row in view, or it moves
  /// the focus.
  @Test func theJumpAtTheThreadStartsAtTheRowInViewAndKeepsTheFocus() throws {
    let fixture = Self.makeFixture()

    try #require(fixture.base.system.perform(AgentCommandVerb.jumpToPrevious.id))

    #expect(fixture.targets.values == [.item(fixture.session.transcript[5].rowKey)])
    #expect(fixture.target.promptFocus == nil && fixture.focus.waits.isEmpty)
  }

  /// A production change that fails this test: at a focused first prompt,
  /// Previous Prompt is available, so Option-Up Arrow stops at the
  /// transcript and `nav.previousGroup` of the window does not get it.
  @Test func theKeyAtAFocusedRowWithNoPromptAboveGoesOnToNav() throws {
    var fixture = ScopedNavigationKeysTests.makeFixture()
    fixture.target.anchors = ScrollAnchorManager { _ in }
    let session = try #require(fixture.target.session)
    let prompt = fixture.path(of: .transcript).appending(session.transcript[0].itemScopeSegment)
    fixture.registry.tree = fixture.registry.tree.merging(nil, by: .scope, at: prompt)
    let log = CommandRunLog()
    let previousGroup = try #require(StandardChords.previousGroupKeys[.cua])
    fixture.registry.register(
      .makeRecording(id: ScopedNavigationKeysTests.navPreviousGroupID, keys: [.cua: previousGroup], log: log),
      at: fixture.thread)

    try #require(fixture.registry.performKey(previousGroup.asSequence, mode: .cua, at: prompt))

    #expect(log.runs.map(\.id) == [ScopedNavigationKeysTests.navPreviousGroupID])
  }
}
