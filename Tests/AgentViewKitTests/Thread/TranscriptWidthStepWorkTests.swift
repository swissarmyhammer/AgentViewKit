import AppKit
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The work of the virtual stack of a thread in a width animation, such as
/// the animation of the chat when the inspector of an app opens (card
/// 01M8YQETVV54385M9RPD8P88RT).
///
/// Testudo measured the Show Inspector command: in the width animation,
/// the body of ``TranscriptRowStack`` was 11% of the main thread. Each frame
/// of the animation is a new width, and each body read the height of each
/// shown row.
///
/// The thread has the height cache of an ``AgentThreadView`` in a window
/// that is never ordered in. The test makes the window narrower in steps,
/// and lays the host out after each step. No window shows.
@MainActor @Suite struct TranscriptWidthStepWorkTests {
  /// The number of the turns of the thread: three rows for each turn.
  static let turns = 80

  /// The number of the width steps.
  static let steps = 10

  /// The change of the width in one step, in points.
  static let step: CGFloat = 4

  /// The most row height reads of the stack for one width step: far less
  /// than the rows of the thread. The rows near the view change their
  /// height with the width, and the other rows keep their height.
  static let readLimitPerStep = 40

  /// A production change that fails this test: the stack reads the height
  /// of each shown row in each width step, so a width animation does work
  /// for each row of a long thread on each frame.
  @Test func aWidthStepReadsTheHeightsOfOnlyTheRowsNearTheView() async throws {
    let name = "widthStepWork"
    let session = SessionModel.preview(transcript: FlickTranscript.items(turns: Self.turns, in: name))
    let thread = try await MovingThread.makeCached(session: session, frames: ManualFrames())
    await thread.finishStart()
    let key = TranscriptRowStack.heightReadCounterKey(for: session)
    BodyEvaluationCounter.reset(key)
    for _ in 0..<Self.steps {
      thread.width.value -= Self.step
      thread.settle()
    }

    let reads = BodyEvaluationCounter.count(key)
    #expect(reads <= Self.steps * Self.readLimitPerStep, "\(reads) reads of \(session.transcript.count) rows")
  }
}
