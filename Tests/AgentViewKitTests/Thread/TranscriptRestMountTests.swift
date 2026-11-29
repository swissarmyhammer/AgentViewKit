import AppKit
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The rest of a thread whose rows came into the list while the rows moved
/// (card ^7625j1b).
///
/// The test shows a ``MovingThread`` of ``answerCount`` agent answers with
/// the height cache of an ``AgentThreadView``
/// (``MovingThread/makeCached(session:frames:)``), and with frames that the
/// test steps by hand (``ManualFrames``). The cache knows the height of
/// each row before the motion, so the test does not show the rows at rest.
/// Then the rows move: the list moves up by ``jumpDistance``, and then by
/// ``lastStepDistance`` in the last step of the motion, so rows come into
/// the list also in that last step. Each row in view comes into the list in
/// the motion and shows its static form. Then the motion ends, the rows
/// come to rest in the next frame (``TranscriptMotionState``). No editor of
/// a row that was static in the motion becomes real at rest with no
/// interaction of the user.
///
/// At rest, the mouse that SwiftUI puts on a row under a still mouse makes
/// no row real, and a real move of the mouse makes the row under it real,
/// and no other row (card ^y4ym5m4).
///
/// The test counts only the editors in view
/// (``MovingThread/textViewsInView``). The rows that the lazy stack keeps
/// out of view, and their number, change with the work on the main actor,
/// such as the work of other tests. A row that was real at rest stays real
/// in the motion (``TranscriptRowHolds/wasRealAtRest``), so such rows do
/// not decide the counts of the test.
@MainActor @Suite struct TranscriptRestMountTests {
  /// The number of answers in the transcript: more than the rows in view.
  static let answerCount = 50

  /// The distance of the first move of the motion, in points: more than
  /// the list makes around the rows in view at the bottom, so the rows in
  /// view after it are rows that the list makes in the motion.
  static let jumpDistance: CGFloat = 1_200

  /// The distance of the last step of the motion, in points: more than the
  /// height of one row, so new rows come into the list in that step.
  static let lastStepDistance: CGFloat = 300

  /// The name of the answer texts of the suite
  /// (``AnswerText/answer(_:in:withCodeFence:)``).
  static let textName = "restMount"

  /// The distance from the center of the view up to the place of the
  /// mouse in the tests of the mouse, in points (card ^st3t0wb).
  ///
  /// The list stays at its offset at rest. At that offset, the center of
  /// the view is in the gap between two rows, so the place of the mouse is
  /// that far above the center, in the row above the gap. Before ^st3t0wb,
  /// the list jumped 28 pt in its first layout at rest, and the center was
  /// in a row.
  static let mouseDistanceAboveCenter: CGFloat = 15

  /// The frames of the queue of the list.
  let frames = ManualFrames()


  /// Shows the list with the height cache at the bottom, moves the rows,
  /// brings new rows into the list in the last step of the motion, ends
  /// the motion, and gives the frame in which the rows come to rest.
  ///
  /// - Returns: The list in its first layout at rest.
  func restAfterAMotion() async throws -> MovingThread {
    let thread = try await MovingThread.makeCached(
      session: .preview(transcript: AnswerText.transcript(count: Self.answerCount, in: Self.textName)), frames: frames)
    thread.startMoving()
    thread.step(by: Self.jumpDistance, isLive: true)
    thread.settle()
    thread.step(by: Self.lastStepDistance, isLive: true)
    try #require(thread.textViewsInView.isEmpty, "a row in view is real in the motion")
    thread.stopMoving()
    frames.advance()
    thread.settle()
    return thread
  }

  /// The place of the mouse in the tests of the mouse: in a row of the
  /// list at rest (``mouseDistanceAboveCenter``).
  ///
  /// - Parameter thread: The list at rest.
  /// - Returns: The place, in the coordinates of the window.
  static func mousePlace(in thread: MovingThread) -> CGPoint {
    let center = thread.centerOfView
    return CGPoint(x: center.x, y: center.y + mouseDistanceAboveCenter)
  }

  /// A production change that fails this test: a row that was static in
  /// the motion shows its real form in the first layout at rest, so the
  /// rows in view mount their editors in one frame.
  @Test func noEditorBecomesRealInTheFirstLayoutAtRest() async throws {
    let thread = try await restAfterAMotion()

    #expect(thread.textViewsInView.isEmpty, "\(thread.textViewsInView.count) editors in view at rest")
  }

  /// A production change that fails this test: the frames of a rest mount
  /// the editors of the rows that were static in the motion, with no
  /// interaction of the user, so the frames of the rest hitch.
  @Test func noEditorBecomesRealInTheFramesOfALongRest() async throws {
    let thread = try await restAfterAMotion()

    frames.advance(ManualFrames.longRest)
    thread.settle()

    #expect(thread.textViewsInView.isEmpty, "\(thread.textViewsInView.count) editors in view at rest")
  }

  /// A production change that fails this test: a list that comes to rest
  /// under a still mouse makes the row under the mouse real, so the rest
  /// mounts editors with no move of the mouse (card ^y4ym5m4, `de7bcece`).
  @Test func aListThatComesToRestUnderAStillMouseMountsNoEditor() async throws {
    let thread = try await restAfterAMotion()
    let place = Self.mousePlace(in: thread)

    try thread.moveMouse(through: [place, place])

    #expect(thread.textViewsInView.isEmpty, "\(thread.textViewsInView.count) editors in view at rest")
  }

  /// A production change that fails this test: a mouse move into a row
  /// at rest mounts no editor, or mounts the editors of more rows than the
  /// row under the mouse (card ^y4ym5m4).
  @Test func aMouseMoveIntoARowAtRestMountsTheEditorOfThatRowOnly() async throws {
    let thread = try await restAfterAMotion()
    let place = Self.mousePlace(in: thread)

    try thread.moveMouse(through: [place, place, CGPoint(x: place.x + 1, y: place.y)])

    #expect(thread.textViewsInView.count == 1, "\(thread.textViewsInView.count) editors in view at rest")
  }
}
