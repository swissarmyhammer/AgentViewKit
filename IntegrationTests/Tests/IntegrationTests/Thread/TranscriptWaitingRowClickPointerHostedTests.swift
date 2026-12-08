import AgentViewKitTestSupport
import AppKit
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// A click on a thread row that waits at rest in the
/// ``TranscriptRowMountQueue`` (card ^9ync5h3, card ^7625j1b).
///
/// The mouse does not hold a row that waits in the queue
/// (``TranscriptRowHolds/keepsRealRow(waitsToMount:)``): at the end of a
/// live motion, the row under the mouse keeps its static form at rest as
/// each other row does. A press of the mouse on such a row makes the row
/// real at once, so a click does not stay on its static form.
///
/// A real move of the mouse into a waiting row makes the row real too, so
/// the first drag on its text selects the text, and a right click on a
/// waiting row makes it real before the menu is built, so the item menu of
/// the real row shows (card ^y4ym5m4, card ^hrpzmvp).
///
/// A SwiftUI gesture reads a click only from a window that is ordered in, so
/// this test is hosted. The test shows one answer row at rest, so the row
/// records the height of its real form. Then the row comes into the list
/// again as a new row in a live motion, and the rows come to rest: the row
/// waits in the queue and shows its static form. The frames of the queue
/// never step (``StillFrames``), so only the click makes the row real.
@Suite(.serialized, .hostedSerially) @MainActor struct TranscriptWaitingRowClickPointerHostedTests {
  /// The size of the window of the harness.
  static let size = CGSize(width: 480, height: 480)

  /// The text of the answer: a paragraph of a few lines that no other test
  /// shows.
  static let answer = """
    The waiting row click answer: the parser reads each line of the file, \
    keeps the tokens of each line, and gives the tokens to the checker, \
    which reads them in order and reports each error that it finds.
    """

  /// The number of passes of the run loop and the render after the click:
  /// the update of the gesture, and the update that the new form of the
  /// row queues.
  static let settlePasses = 2

  /// A production change that fails this test: a press on a row that waits
  /// at rest does not make the row real, so the click reaches no editor.
  @Test func aClickOnARowThatWaitsAtRestMakesTheRowReal() async throws {
    let bed = WaitingRowBed(session: .preview(transcript: [.agent(Self.answer)]))
    let harness = HostedViewHarness(size: Self.size) { WaitingRowBedView(bed: bed) }
    defer { harness.close() }
    bed.enterInALiveMotion()
    harness.render()
    bed.rest()
    harness.render()
    try #require(harness.textViewCount == 0, "the row is real before the click")

    try await harness.sendClick(identifier: ItemRow.identifier(for: bed.entry.rowKey))
    await harness.settle(passes: Self.settlePasses)

    #expect(harness.textViewCount > 0)
  }

  /// The inset of the ends of a drag from the edges of the text view, in
  /// points: inside the first and the last line of the text.
  static let dragInset: CGFloat = 4

  /// Brings the one row of a bed that the harness showed at rest into the
  /// list again in a live motion, and brings the rows to rest, so the row
  /// waits in the queue and shows its static form.
  ///
  /// - Parameters:
  ///   - harness: The harness of the bed.
  ///   - bed: The bed of the row.
  static func showWaitingRow(in harness: HostedViewHarness<some View>, bed: WaitingRowBed) throws {
    bed.enterInALiveMotion()
    harness.render()
    bed.rest()
    harness.render()
    try #require(harness.textViewCount == 0, "the row is real before an interaction")
  }

  /// A production change that fails this test: a mouse move into a row
  /// that waits at rest keeps the row static, so the drag that follows
  /// reaches no editor and selects no text, and nothing is copied.
  @Test func aDragAfterAMouseMoveIntoAWaitingRowSelectsAndCopiesTheText() async throws {
    let bed = WaitingRowBed(session: .preview(transcript: [.agent(Self.answer)]))
    let harness = HostedViewHarness(size: Self.size) { WaitingRowBedView(bed: bed) }
    defer { harness.close() }
    try Self.showWaitingRow(in: harness, bed: bed)
    let center = try harness.windowCenter(of: ItemRow.identifier(for: bed.entry.rowKey))
    try harness.moveMouse(through: [center, center, NSPoint(x: center.x + 1, y: center.y)])
    await harness.settle(passes: Self.settlePasses)
    let text = try #require(harness.textView(showing: Self.answer), "the mouse move did not make the row real")
    let frame = text.convert(text.bounds, to: nil)

    try await harness.sendDrag(
      from: NSPoint(x: frame.minX + Self.dragInset, y: frame.maxY - Self.dragInset),
      to: NSPoint(x: frame.maxX - Self.dragInset, y: frame.minY + Self.dragInset))

    let selected = (text.string as NSString).substring(with: text.selectedRange())
    try #require(!selected.isEmpty, "the drag selected no text")
    // ⌘C of the text view (`copy(_:)`) declares its writable types and writes
    // its selection to the general pasteboard with this call; the test
    // writes it to a pasteboard of its own, so the clipboard of the user
    // does not change.
    try NSPasteboard.withIsolated { pasteboard in
      let wrote = text.writeSelection(to: pasteboard, types: text.writablePasteboardTypes)
      try #require(wrote, "the text view wrote no selection")
      #expect(pasteboard.string(forType: .string) == selected)
    }
  }

  /// The length of a drag along a line of the static text, in points: a
  /// few characters of the line.
  static let dragLength: CGFloat = 60

  /// A production change that fails this test: the mouse-down of a press on
  /// the static text of a row that waits at rest goes to the static form and
  /// not to the editor that the press mounts, so a drag with no mouse move
  /// before it selects no text (card ^hrpzmvp).
  @Test func aDragOnTheStaticTextOfAWaitingRowSelectsTheText() async throws {
    let bed = WaitingRowBed(session: .preview(transcript: [.agent(Self.answer)]))
    let harness = HostedViewHarness(size: Self.size) { WaitingRowBedView(bed: bed) }
    defer { harness.close() }
    try Self.showWaitingRow(in: harness, bed: bed)
    harness.orderInOffScreen()
    await harness.settle(passes: Self.settlePasses)
    let start = try harness.windowCenter(of: ItemRow.identifier(for: bed.entry.rowKey))

    try await harness.sendDrag(from: start, to: NSPoint(x: start.x + Self.dragLength, y: start.y))
    await harness.settle(passes: Self.settlePasses)

    let text = try #require(harness.textView(showing: Self.answer), "the drag did not make the row real")
    let selected = (text.string as NSString).substring(with: text.selectedRange())
    #expect(!selected.isEmpty, "the drag selected no text")
  }

  /// A production change that fails this test: a right click on the code
  /// block of a row that waits at rest keeps the row static, so the menu
  /// that shows has no Copy Code Block.
  @Test func aRightClickOnTheCodeOfAWaitingRowShowsCopyCodeBlock() throws {
    let bed = WaitingRowBed(session: .preview(transcript: [.agent(CodeBlockAnswerFixture.markdown)]))
    let harness = HostedViewHarness(size: Self.size) { WaitingRowBedView(bed: bed) }
    defer { harness.close() }
    harness.render()
    let code = try harness.windowCenter(of: CodeBlockView.identifier)
    try Self.showWaitingRow(in: harness, bed: bed)

    let menu = try #require(try harness.contextMenu(at: code), "the right click shows no menu")

    #expect(menu.items.map(\.title).contains(AgentCommandVerb.copyCodeBlock.title))
  }
}

/// The model of a ``WaitingRowBedView``: one row of a thread, with the
/// queue, the heights and the motion signal of a thread.
@MainActor @Observable final class WaitingRowBed {
  /// The session whose one entry the bed shows.
  @ObservationIgnored let session: SessionModel

  /// The heights of the static row: the record of the real row.
  @ObservationIgnored let heights = TranscriptStaticRowHeights()

  /// The queue of the row, whose frames never step.
  @ObservationIgnored let mounts = TranscriptRowMountQueue(frames: StillFrames())

  /// The cache of the EditorKit models of the row, as a thread gives it.
  @ObservationIgnored let cache = CodeBlockModelCache(limit: CodeBlockModelCache.threadLimit)

  /// The identity of the row. A new identity is a new row, as the list
  /// makes for a row that comes into it.
  private(set) var rowIdentity = 0

  /// Whether the rows move in a live motion of the user.
  private(set) var rowsMoveLive = false

  /// Makes the bed of the one entry of `session`, at rest.
  ///
  /// - Parameter session: The session.
  init(session: SessionModel) {
    self.session = session
  }

  /// The entry of the row.
  var entry: TranscriptEntry {
    session.transcript[0]
  }

  /// Brings the row into the list again as a new row in a live motion. The
  /// row shows its static form, and its mount waits from its start.
  func enterInALiveMotion() {
    rowIdentity += 1
    rowsMoveLive = true
  }

  /// Brings the rows to rest after a live motion.
  func rest() {
    rowsMoveLive = false
  }
}

/// The row of a ``WaitingRowBed``, with the environment of a thread, at the
/// top of the window.
struct WaitingRowBedView: View {
  /// The bed of the row.
  let bed: WaitingRowBed

  var body: some View {
    let rowsMoveLive = bed.rowsMoveLive
    TranscriptRowElement(
      slot: TranscriptRowSlot(position: 0, entry: bed.entry), isLast: false, lines: [],
      entersWhileMoving: rowsMoveLive)
      .id(bed.rowIdentity)
      .modifier(TranscriptRowsHitTest(rowsMoveLive: rowsMoveLive))
      .fixedSize(horizontal: false, vertical: true)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      .environment(\.transcriptRowsMove, rowsMoveLive)
      .environment(\.transcriptRowsMoveLive, rowsMoveLive)
      .environment(\.staticRowHeights, bed.heights)
      .environment(\.transcriptRowMounts, bed.mounts)
      .environment(\.sessionModel, bed.session)
      .environment(\.codeBlockModelCache, bed.cache)
      .threadTextSelection()
      .agentCommandScope(session: bed.session)
      .transaction { $0.disablesAnimations = true }
  }
}

/// The frames of a queue that never step: a source that records no step.
@MainActor final class StillFrames: TranscriptFrameSource {
  func start(_ step: @escaping @MainActor () -> Void) {}

  func stop() {}

  func attach(to view: NSView) {}
}

extension HostedViewHarness {
  /// The number of EditorKit text views in the host.
  var textViewCount: Int {
    views(ofType: NSTextView.self, in: hostingView).count
  }

  /// The first EditorKit text view in the host that shows `text`, or `nil`.
  ///
  /// - Parameter text: The text of the view.
  /// - Returns: The text view.
  func textView(showing text: String) -> NSTextView? {
    views(ofType: NSTextView.self, in: hostingView).first { $0.string == text }
  }

  /// Sends the mouse into the host at the first point, and then to each
  /// other point in order, as the tracking area of the host gives the moves
  /// of a person (card ^y4ym5m4).
  ///
  /// The host first takes `mouseEntered(with:)`: with no enter, SwiftUI
  /// hit-tests no hover responder for a move. Two points at the same place
  /// are no move of the mouse.
  ///
  /// SwiftUI drops the enter and each move while the cursor of the window
  /// server is hidden, as it is while the user types in the front app
  /// (card ^pjfzep0). Thus the events go to the host with a visible cursor
  /// (``CursorOverride``), so the state of the cursor outside the test
  /// process does not decide the result.
  ///
  /// - Parameter points: The places of the mouse, in the coordinates of the
  ///   window.
  /// - Throws: ``WaitingRowBedError/noMouseEvent`` when AppKit gives no
  ///   event, or ``CursorOverrideError/noHiddenMethod`` when the cursor
  ///   state cannot be set.
  func moveMouse(through points: [NSPoint]) throws {
    try CursorOverride.withCursor(hidden: false) {
      try sendMoves(through: points)
    }
  }

  /// Sends the enter and each move to the host (``moveMouse(through:)``).
  ///
  /// - Parameter points: The places of the mouse, in the coordinates of the
  ///   window.
  /// - Throws: ``WaitingRowBedError/noMouseEvent`` when AppKit gives no
  ///   event.
  private func sendMoves(through points: [NSPoint]) throws {
    for (number, point) in points.enumerated() {
      let event = NSEvent.mouseEvent(
        with: .mouseMoved, location: point, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
        context: nil, eventNumber: number, clickCount: 0, pressure: 0)
      guard let event else { throw WaitingRowBedError.noMouseEvent }
      if number == .zero {
        hostingView.mouseEntered(with: event)
      } else {
        hostingView.mouseMoved(with: event)
      }
      render()
    }
  }
}

/// The failure of a mouse move of a ``WaitingRowBed`` test.
enum WaitingRowBedError: Error {
  /// AppKit gave no mouse event.
  case noMouseEvent
}
