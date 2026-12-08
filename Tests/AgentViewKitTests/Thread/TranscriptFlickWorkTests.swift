import AppKit
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The SwiftUI work on the main thread while a live flick moves a thread
/// (card ^9ync5h3).
///
/// The thread has the height cache of an ``AgentThreadView``, and shows the
/// turns of the flick trace harness (``FlickTranscript``). The test moves
/// the thread up from the bottom in a live scroll, and lays the host out
/// after each step. The frames of the queue of the rows are steps by hand
/// (``ManualFrames``), and no frame comes, so the motion does not end.
@MainActor @Suite struct TranscriptFlickWorkTests {
  /// The number of the turns of the flick.
  static let flickTurns = 50

  /// The number of the steps of the flick.
  static let flickSteps = 150

  /// The distance of one step of the flick, in points: the step of the
  /// flick trace harness.
  static let flickStep: CGFloat = 40

  /// Whether the host puts the agent command scope of the session around
  /// the list, as each ``AgentThreadView`` does (card ^ncd6pyn): each test
  /// runs with no scope and in a scope.
  ///
  /// In a scope, each EditorKit button and each item scope in the list
  /// publishes the focused path of EditorKit (`FocusedValues.commandPath`).
  /// SwiftUI evaluates each view that reads that value again when such a
  /// view comes into the list, so a test with no scope does not see the
  /// work that a row which reads the focused path in its body adds.
  nonisolated static let scopes = [false, true]

  /// The ``BodyEvaluationCounter`` keys whose count grows when the stack
  /// makes the row of a row key: the body of its real row (``ItemRow``) and
  /// the body of its flat form (``TranscriptFlatRow``). Each one evaluates
  /// its body only when the stack makes the row, or when the row changes
  /// form.
  ///
  /// - Parameter rowKey: The row key of the entry.
  /// - Returns: The keys.
  static func makeKeys(of rowKey: String) -> [String] {
    [ItemRow.counterKey(for: rowKey), TranscriptFlatRow.counterKey(for: rowKey)]
  }

  /// A production change that fails this test: the list of the rows reads
  /// the scroll position in its body. SwiftUI writes the position each time
  /// a new row comes to the top edge of the list, so each such write in the
  /// flick evaluates the list again.
  @Test(arguments: Self.scopes)
  func aFlickEvaluatesNoListOfTheRows(isInCommandScope: Bool) async throws {
    let name = "flickListWork\(isInCommandScope)"
    let session = SessionModel.preview(transcript: FlickTranscript.items(turns: Self.flickTurns, in: name))
    let thread = try await MovingThread.makeCached(
      session: session, frames: ManualFrames(), isInCommandScope: isInCommandScope)
    thread.startMoving()
    let key = ConversationLayout.counterKey(prefix: ConversationLayout.listCounterKeyPrefix, for: thread.anchors)
    BodyEvaluationCounter.reset(key)

    for _ in 0..<Self.flickSteps {
      thread.step(by: Self.flickStep, isLive: true)
    }

    #expect(BodyEvaluationCounter.count(key) == 0)
  }

  /// A production change that fails this test: the virtual stack of the
  /// rows computes its geometry in each body, so each change of the rows in
  /// view reads the height of each shown row again, also when no height
  /// changes (card ^kr7cx7b).
  @Test(arguments: Self.scopes)
  func aFlickReadsNoRowHeightWhenNoHeightChanges(isInCommandScope: Bool) async throws {
    let name = "flickHeightReads\(isInCommandScope)"
    let session = SessionModel.preview(transcript: FlickTranscript.items(turns: Self.flickTurns, in: name))
    let thread = try await MovingThread.makeCached(
      session: session, frames: ManualFrames(), isInCommandScope: isInCommandScope)
    thread.startMoving()
    let key = TranscriptRowStack.heightReadCounterKey(for: session)
    BodyEvaluationCounter.reset(key)

    for _ in 0..<Self.flickSteps {
      thread.step(by: Self.flickStep, isLive: true)
    }

    #expect(BodyEvaluationCounter.count(key) == 0)
  }

  /// A production change that fails this test: the window of the virtual
  /// stack of the rows evaluates its body on each change of the rows in
  /// view, and not only when it must mount a row that comes into view
  /// (card ^kr7cx7b). Each body makes the `ForEach` of the mounted rows
  /// again. In a flick, a row leaves the view at one edge for each row that
  /// comes into it at the other edge, so that window evaluates its body
  /// about two times for each row that it makes.
  @Test(arguments: Self.scopes)
  func aFlickEvaluatesTheWindowOnlyToMountARow(isInCommandScope: Bool) async throws {
    let name = "flickWindowWork\(isInCommandScope)"
    let session = SessionModel.preview(transcript: FlickTranscript.items(turns: Self.flickTurns, in: name))
    let thread = try await MovingThread.makeCached(
      session: session, frames: ManualFrames(), isInCommandScope: isInCommandScope)
    thread.startMoving()
    let windowKey = TranscriptRowWindow.counterKey(for: session)
    let rowKeys = session.transcript.flatMap { Self.makeKeys(of: $0.rowKey) }
    BodyEvaluationCounter.reset([windowKey] + rowKeys)

    for _ in 0..<Self.flickSteps {
      thread.step(by: Self.flickStep, isLive: true)
    }

    let madeRows = rowKeys.map(BodyEvaluationCounter.count).reduce(0, +)
    #expect(BodyEvaluationCounter.count(windowKey) <= madeRows)
  }

  /// A production change that fails this test: a row that the stack makes
  /// in a live flick builds the views of its real row (the item view, its
  /// content, its responses and its buttons), and not one flat view of its
  /// pictures (``TranscriptFlatRow``).
  @Test(arguments: Self.scopes)
  func aFlickBuildsNoRealRowForARowThatComesIn(isInCommandScope: Bool) async throws {
    let name = "flickFlatRows\(isInCommandScope)"
    let session = SessionModel.preview(transcript: FlickTranscript.items(turns: Self.flickTurns, in: name))
    let thread = try await MovingThread.makeCached(
      session: session, frames: ManualFrames(), isInCommandScope: isInCommandScope)

    let (made, real) = Self.flickBodies(of: thread)

    try #require(made > 0, "no row came in")
    #expect(real == 0)
  }

  /// A production change that fails this test: a message row with a
  /// footer of ``MessageActions`` that the stack makes in a live flick
  /// builds the views of its real row, and not one flat view whose footer
  /// is a chrome line (card ^grwk69d).
  @Test(arguments: Self.scopes)
  func aFlickBuildsNoRealRowForAMessageWithActionsThatComesIn(isInCommandScope: Bool) async throws {
    let name = "flickFlatActions\(isInCommandScope)"
    let session = SessionModel.preview(transcript: FlickTranscript.items(turns: Self.flickTurns, in: name))
    let thread = try await MovingThread.makeCached(
      session: session, frames: ManualFrames(), messageFooter: TranscriptRowFixtures.messageActions,
      isInCommandScope: isInCommandScope)

    let (made, real) = Self.flickBodies(of: thread)

    try #require(made > 0, "no row came in")
    #expect(real == 0)
  }

  /// Moves a thread up in a live flick of ``flickSteps`` steps, and counts
  /// the rows that the stack made and the bodies of the views of real rows
  /// in the flick.
  ///
  /// - Parameter thread: The thread, at rest.
  /// - Returns: The count of the bodies of the static rows that the stack
  ///   made, and the count of the bodies of the views of their real rows
  ///   (``TranscriptFlatRowTests/realViewKeys(of:)``).
  static func flickBodies(of thread: MovingThread) -> (made: Int, real: Int) {
    thread.startMoving()
    let rowKeys = thread.session.transcript.map(\.rowKey)
    let madeKeys = rowKeys.map(TranscriptStaticRow.counterKey(for:))
    let realKeys = rowKeys.flatMap(TranscriptFlatRowTests.realViewKeys(of:))
    BodyEvaluationCounter.reset(madeKeys + realKeys)

    for _ in 0..<flickSteps {
      thread.step(by: flickStep, isLive: true)
    }

    let total = { (keys: [String]) in keys.map(BodyEvaluationCounter.count).reduce(0, +) }
    return (total(madeKeys), total(realKeys))
  }

  /// The number of the first steps of a flick in which the stack does not
  /// know the direction of the motion yet: the steps before the steady
  /// flick.
  static let warmUpSteps = 10

  /// A production change that fails this test: the window of the virtual
  /// stack mounts a row only when the row comes into view, so the first
  /// frame of each new row (its make, its layout and its draw) is a frame
  /// in which the row is in view.
  ///
  /// The test lays the host out and runs one pass of the main run loop
  /// after each step, so the list reports its rows in view. A row counts
  /// when the step that first shows it also made it (``makeKeys(of:)``).
  @Test(arguments: Self.scopes)
  func aSteadyFlickMountsNoRowInTheStepThatShowsIt(isInCommandScope: Bool) async throws {
    let name = "flickLeadRow\(isInCommandScope)"
    let session = SessionModel.preview(transcript: FlickTranscript.items(turns: Self.flickTurns, in: name))
    let thread = try await MovingThread.makeCached(
      session: session, frames: ManualFrames(), isInCommandScope: isInCommandScope)
    thread.startMoving()
    let rowKeys = session.transcript.map(\.rowKey)
    let makes = { (key: String) in Self.makeKeys(of: key).map(BodyEvaluationCounter.count).reduce(0, +) }
    var shown = thread.rowKeysInView
    var steadyRows: [String] = []
    var madeInView: [String] = []

    for step in 0..<Self.flickSteps {
      let before = Dictionary(uniqueKeysWithValues: rowKeys.map { ($0, makes($0)) })
      thread.step(by: Self.flickStep, isLive: true)
      thread.settle()
      let new = thread.rowKeysInView.subtracting(shown)
      shown.formUnion(new)
      if step >= Self.warmUpSteps {
        steadyRows.append(contentsOf: new)
        madeInView.append(contentsOf: new.filter { makes($0) > before[$0, default: .zero] })
      }
    }

    try #require(!steadyRows.isEmpty, "no row came into view in the steady flick")
    #expect(madeInView.count == 0)
  }

  /// A production change that fails this test: a scroll step that mounts
  /// no row still runs SwiftUI work of the list: an action of the scroll
  /// offset of the list or of the report of the rows in view of the stack
  /// (a transaction of SwiftUI on each frame), or a body, such as the body
  /// of the binding of the scroll position when SwiftUI writes the
  /// position as a new row comes to the top edge.
  @Test(arguments: Self.scopes)
  func aStepThatMountsNoRowRunsNoWorkOfTheList(isInCommandScope: Bool) async throws {
    let name = "flickIdleSteps\(isInCommandScope)"
    let session = SessionModel.preview(transcript: FlickTranscript.items(turns: Self.flickTurns, in: name))
    let thread = try await MovingThread.makeCached(
      session: session, frames: ManualFrames(), isInCommandScope: isInCommandScope)
    thread.startMoving()
    let mountKeys = [TranscriptRowWindow.counterKey(for: session)]
      + session.transcript.flatMap { Self.makeKeys(of: $0.rowKey) }
    let workKeys =
      [TranscriptRowWindow.reportCounterKey(for: session)]
      + [
        ConversationLayout.offsetCounterKeyPrefix, ConversationLayout.positionCounterKeyPrefix,
        ConversationLayout.listCounterKeyPrefix,
      ].map { ConversationLayout.counterKey(prefix: $0, for: thread.anchors) }
    let total = { (keys: [String]) in keys.map(BodyEvaluationCounter.count).reduce(0, +) }
    var idleSteps = 0
    var idleWork = 0

    for _ in 0..<Self.flickSteps {
      let mountsBefore = total(mountKeys)
      let workBefore = total(workKeys)
      thread.step(by: Self.flickStep, isLive: true)
      if total(mountKeys) == mountsBefore {
        idleSteps += 1
        idleWork += total(workKeys) - workBefore
      }
    }

    try #require(idleSteps > 0, "each step mounted a row")
    #expect(idleWork == 0)
  }
}
