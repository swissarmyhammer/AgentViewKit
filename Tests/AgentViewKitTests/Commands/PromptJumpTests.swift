import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsTestSupport
import EditorCommandsUI
import FoundationModelsACPClient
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

  /// The harness of the command tests: the thread scope with the transcript
  /// scope and the item scope of each row, and scroll anchors that record
  /// each scroll target.
  struct Fixture {
    /// The harness fixture.
    let base: AgentCommandsTests.Fixture
    /// The session of the thread.
    let session: SessionModel
    /// The scroll targets of the anchors, in order.
    let targets: ReportRecorder<ScrollAnchorTarget>
  }

  /// Makes a command fixture with the rows of ``makeSession()``, the last
  /// row in view, and a command system on the target.
  static func makeFixture() -> Fixture {
    let session = makeSession()
    let targets = ReportRecorder<ScrollAnchorTarget>()
    let anchors = ScrollAnchorManager { targets.report($0) }
    anchors.noteVisible(ids: [session.transcript[6].rowKey], distanceFromBottom: 0)
    let items = session.transcript.map {
      AgentCommandsTests.Item(segment: $0.itemScopeSegment, subject: $0)
    }
    let base = AgentCommandsTests.makeFixture(session: session, items: items) { target in
      target.anchors = anchors
      target.system = CommandSystem()
    }
    return Fixture(base: base, session: session, targets: targets)
  }

  /// A production change that fails this test: Option-Up Arrow at a focused
  /// reply row does not reach Previous Prompt with the path of the row, so
  /// the jump starts at the first row in view, or it requests no focus.
  @Test func theKeyAtAFocusedRowJumpsFromThatRowAndRequestsTheFocus() throws {
    let fixture = Self.makeFixture()
    let reply = Self.rowPath(at: 4, in: fixture.session)
    let previousGroup = try #require(StandardChords.previousGroupKeys[.cua])

    try #require(fixture.base.system.registry.performKey(previousGroup.asSequence, mode: .cua, at: reply))

    #expect(fixture.targets.values == [.item(fixture.session.transcript[3].rowKey)])
    #expect(fixture.base.target.promptFocus != nil)
    fixture.base.target.promptFocus?.cancel()
  }

  /// A production change that fails this test: with the focus at the thread
  /// scope, the jump does not start at the first row in view, or it requests
  /// the focus.
  @Test func theJumpAtTheThreadStartsAtTheRowInViewAndKeepsTheFocus() throws {
    let fixture = Self.makeFixture()

    try #require(fixture.base.system.perform(AgentCommandVerb.jumpToPrevious.id))

    #expect(fixture.targets.values == [.item(fixture.session.transcript[5].rowKey)])
    #expect(fixture.base.target.promptFocus == nil)
  }
}
