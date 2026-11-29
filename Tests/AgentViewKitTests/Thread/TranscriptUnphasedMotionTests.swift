import AppKit
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// A move of the content of a thread for which SwiftUI reports no live
/// scroll phase (card ^5tkkb4g).
///
/// In a real-scroll trace, the first flick of a thread reported no
/// `.interacting` phase: the phase stayed idle, the scroll geometry of the
/// list moved on each frame, and the rows that came into view mounted their
/// editors. The list then takes free steps of its offset in consecutive
/// frames as a live motion (``TranscriptUnphasedScroll``,
/// ``TranscriptMotionState/noteUnphasedMotion()``).
@MainActor @Suite struct TranscriptUnphasedMotionTests {
  /// The offset of the first sample of a test, in points.
  static let startOffset: CGFloat = 1_000

  /// The distance of one free step, in points.
  static let stepDistance: CGFloat = 40

  /// The size of the content of the samples, in points.
  static let contentSize = CGSize(width: 600, height: 20_000)

  /// The size of the container of the samples, in points.
  static let containerSize = CGSize(width: 600, height: 800)

  /// A sample of the scroll geometry of a list.
  ///
  /// - Parameters:
  ///   - step: The number of steps of ``stepDistance`` up from
  ///     ``startOffset``.
  ///   - contentHeight: The height of the content.
  ///   - listWrites: The number of writes of the list to its scroll
  ///     position.
  /// - Returns: The sample.
  static func sample(
    step: Int, contentHeight: CGFloat = contentSize.height, listWrites: Int = 0
  ) -> TranscriptScrollSample {
    TranscriptScrollSample(
      offsetY: startOffset - CGFloat(step) * stepDistance,
      contentSize: CGSize(width: contentSize.width, height: contentHeight), containerSize: containerSize,
      insets: EdgeInsets(), listWrites: listWrites)
  }

  /// Records `samples` in order.
  ///
  /// - Parameters:
  ///   - samples: The samples.
  ///   - scroll: The record of the free steps.
  /// - Returns: The number of free steps after the last sample.
  static func record(_ samples: [TranscriptScrollSample], in scroll: TranscriptUnphasedScroll) -> Int {
    samples.map { scroll.record($0) }.last ?? .zero
  }

  /// A production change that fails this test: a free step of the
  /// content with an idle phase does not make a live motion, so the rows
  /// that come into view in a flick with no live phase mount their
  /// editors.
  @Test func aMotionWithNoLivePhaseIsALiveMotion() {
    var motion = TranscriptMotionState()

    motion.noteUnphasedMotion()

    #expect(motion.isLiveMoving)
  }

  /// A production change that fails this test: the end of a motion with no
  /// live phase does not bring the rows to rest in the next frame, so the
  /// rows stay static after the content stops.
  @Test func aMotionWithNoLivePhaseComesToRestInTheFrameAfterItsEnd() {
    var motion = TranscriptMotionState()
    motion.noteUnphasedMotion()

    let ends = motion.endUnphasedMotion()
    motion.endMotion()

    #expect(ends && !motion.isMoving)
  }

  /// A production change that fails this test: a free step in a live phase
  /// takes the motion from the phase, so a frame with no free step ends a
  /// flick that SwiftUI reports while the user still scrolls.
  @Test func aFreeStepInALivePhaseKeepsTheMotionOfThePhase() {
    var motion = TranscriptMotionState()
    _ = motion.note(.interacting)

    motion.noteUnphasedMotion()
    _ = motion.endUnphasedMotion()

    #expect(motion.isLiveMoving)
  }

  /// A production change that fails this test: an offset change with the
  /// same sizes and no write of the list is not a free step, so a flick
  /// with no live phase is not seen.
  @Test func anOffsetChangeWithTheSameSizesIsAFreeStep() {
    let scroll = TranscriptUnphasedScroll()

    #expect(Self.record([Self.sample(step: 0), Self.sample(step: 1)], in: scroll) == 1)
  }

  /// A production change that fails this test: the scroll that a write of
  /// the list to its scroll position applies, such as a jump to a row, is a
  /// free step.
  @Test func theOffsetChangeAfterAWriteOfTheListIsNoFreeStep() {
    let scroll = TranscriptUnphasedScroll()

    #expect(
      Self.record([Self.sample(step: 0), Self.sample(step: 1, listWrites: 1)], in: scroll) == 0)
  }

  /// A production change that fails this test: an offset change with a new
  /// content height, such as the move of the bottom anchor when a streamed
  /// row grows, is a free step.
  @Test func anOffsetChangeWithANewContentHeightIsNoFreeStep() {
    let scroll = TranscriptUnphasedScroll()
    let taller = Self.contentSize.height + Self.stepDistance

    #expect(
      Self.record([Self.sample(step: 0), Self.sample(step: 1, contentHeight: taller)], in: scroll)
        == 0)
  }

  /// A production change that fails this test: an offset change in a live
  /// phase is a free step, so each frame of a normal flick runs an action
  /// of the list.
  @Test func noOffsetChangeInALivePhaseIsAFreeStep() {
    let scroll = TranscriptUnphasedScroll()
    scroll.notePhase(.interacting)

    #expect(Self.record([Self.sample(step: 0), Self.sample(step: 1)], in: scroll) == 0)
  }

  /// A production change that fails this test: a free step in the frame
  /// after a free step does not move the rows, so a flick with no live
  /// phase is never a motion.
  @Test func aFreeStepInTheFrameAfterAFreeStepMovesTheRows() {
    let scroll = TranscriptUnphasedScroll()
    _ = scroll.noteStep(continuesMotion: false)
    _ = scroll.noteFrame()

    #expect(scroll.noteStep(continuesMotion: false))
  }

  /// A production change that fails this test: two free steps in one frame
  /// move the rows, so one jump that is not a write of the list, such as a
  /// jump of the minimap, makes the rows of the jump wait as rows of a
  /// motion.
  @Test func twoFreeStepsInOneFrameDoNotMoveTheRows() {
    let scroll = TranscriptUnphasedScroll()
    _ = scroll.noteStep(continuesMotion: false)

    #expect(!scroll.noteStep(continuesMotion: false))
  }
}

/// The rows of a thread in a move of the content with no live scroll phase
/// (card ^5tkkb4g).
///
/// The test moves the clip view of a ``MovingThread`` with no live scroll
/// notice, so SwiftUI reports no live phase, and gives one frame
/// (``ManualFrames``) between the steps, as the display gives one frame
/// between the steps of a flick.
@MainActor @Suite(.serialized) struct TranscriptUnphasedMotionMountTests {
  /// The number of answers in the transcript: many more rows than the list
  /// shows.
  static let answerCount = 120

  /// The number of small steps of the motion, each in its own frame.
  static let smallStepCount = 3

  /// The distance of each small step, in points.
  static let smallStepDistance: CGFloat = 150

  /// The distance of the last step of the motion, in points: many times the
  /// height of the list, so the rows in view after it were never in view.
  static let farStepDistance: CGFloat = 6_000

  /// The name of the answer texts of the suite
  /// (``AnswerText/answer(_:in:withCodeFence:)``).
  static let textName = "unphasedFlick"

  /// The frames of the queue of the list.
  let frames = ManualFrames()

  /// A production change that fails this test: the list takes the frames
  /// of a move with no live phase as frames at rest, so the rows that come
  /// into view in the move mount their editors.
  @Test func theRowsOfAMoveWithNoLivePhaseMountNoEditorInView() async throws {
    let session = SessionModel.preview(transcript: AnswerText.transcript(count: Self.answerCount, in: Self.textName))
    let thread = try await MovingThread.makeCached(session: session, frames: frames)
    await thread.finishStart()
    let atRest = thread.rowKeysInView

    for _ in 0..<Self.smallStepCount {
      thread.step(by: Self.smallStepDistance, isLive: false)
      thread.settle()
      frames.advance()
    }
    thread.step(by: Self.farStepDistance, isLive: false)
    thread.settle()

    try #require(
      !thread.rowKeysInView.isEmpty && thread.rowKeysInView.isDisjoint(with: atRest),
      "rows in view \(thread.rowKeysInView.sorted()) at rest \(atRest.sorted())")
    #expect(thread.textViewsInView.isEmpty, "\(thread.textViewsInView.count) editors in view")
  }
}
