import AppKit
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The rows of a real recorded session in a thread that moves (card
/// ^3gqqhkw).
///
/// The real-host bench of card ^tkd007j flicked the session "Monday
/// Stocks" in a bare ``ConversationView``: the view of the session alone,
/// with no ``AgentThreadView`` around it and no store of the expanded blocks
/// in the environment. In 7 flicks, the rows mounted an EditorKit editor 151
/// times. The tests show the same entries (``RecordedSessionTranscript``),
/// and flick the list from the bottom to the top and back. The frames of
/// the queue of the rows are steps by hand (``ManualFrames``).
///
/// EditorKit keeps the work of a text that it laid out before, so each
/// test shows texts of its own, and the suite runs its tests one at a time.
@MainActor @Suite(.serialized) struct RecordedSessionFlickTests {
  /// The distance of each live step of a flick, in points: less than the
  /// height of the list, so each row that the flick passes comes into view.
  static let stepDistance: CGFloat = 150

  /// The number of flicks: up, down, up and down, as a user reads a
  /// session again.
  static let flickCount = 4

  /// The frames of the queue of the list.
  let frames = ManualFrames()

  /// A production change that fails this test: a row kind of the session
  /// gets no chrome rule of the height cache, such as a collapsed thought
  /// or a tool call that comes only as a tool call update with no kind.
  /// Such a row has no height from data, so it shows its real form in a
  /// motion until its first layout.
  @Test func noEntryOfTheSessionIsUncovered() throws {
    let session = SessionModel.preview(transcript: RecordedSessionTranscript.items(in: "covered"))
    try #require(session.transcript.count == RecordedSessionTranscript.entryCount)

    let uncovered = session.transcript.filter { entry in
      TranscriptRowContent(entry: entry, isExpanded: false).kind == .uncovered
    }

    #expect(uncovered.isEmpty, "uncovered rows: \(uncovered.map(\.rowKey))")
  }

  /// A production change that fails this test: a bare ``ConversationView``
  /// with no store of the expanded blocks in its environment makes no
  /// height cache. Each row then has no height until its first real
  /// layout, so a row that a flick brings into view for the first time
  /// mounts its editors in the motion.
  @Test func flicksOfABareThreadMountNoEditor() async throws {
    let session = SessionModel.preview(transcript: RecordedSessionTranscript.items(in: "bareFlicks"))
    let thread = try MovingThread(session: session, frames: frames)
    thread.settle()
    await thread.heights.cache?.finishPendingHeights()
    await thread.finishStart()

    let mounts = flickMounts(of: thread)

    #expect(mounts == 0, "\(mounts) editors mounted in \(Self.flickCount) flicks")
  }

  /// Moves the list in ``flickCount`` flicks, each from one end of the
  /// list to the other end, and comes to rest after each flick.
  ///
  /// - Parameter thread: The list at rest at the bottom.
  /// - Returns: The number of editors that the rows mounted while the
  ///   rows moved.
  func flickMounts(of thread: MovingThread) -> Int {
    (0..<Self.flickCount).map { flick in
      flickMounts(of: thread, up: flick.isMultiple(of: 2))
    }.reduce(0, +)
  }

  /// Moves the list in one live flick to its top or to its bottom, and
  /// then brings the rows to rest.
  ///
  /// - Parameters:
  ///   - thread: The list at rest.
  ///   - up: Whether the flick goes to the top of the list. Else it goes
  ///     to the bottom.
  /// - Returns: The number of editors that the rows mounted in the flick.
  func flickMounts(of thread: MovingThread, up: Bool) -> Int {
    thread.startMoving()
    let record = EditorMountRecord(thread.textViews)
    for distance in flickSteps(of: thread, up: up) {
      thread.step(by: distance, isLive: true)
      thread.settle()
      record.note(thread.textViews)
    }
    thread.stopMoving()
    frames.advance()
    thread.settle()
    return record.mountCount
  }

  /// The live steps that move the list from its offset to its top or to
  /// its bottom: steps of ``stepDistance``, and one shorter last step.
  ///
  /// - Parameters:
  ///   - thread: The list.
  ///   - up: Whether the steps go to the top. A step up has a positive
  ///     distance (``MovingThread/step(by:isLive:)``).
  /// - Returns: The distance of each step.
  func flickSteps(of thread: MovingThread, up: Bool) -> [CGFloat] {
    let clip = thread.scrollView.contentView
    let contentHeight = thread.scrollView.documentView?.frame.height ?? .zero
    let bottom = max(contentHeight - clip.bounds.height, .zero)
    let offset = clip.bounds.origin.y
    let length = up ? offset : bottom - offset
    let fullSteps = Int(length / Self.stepDistance)
    let rest = length - CGFloat(fullSteps) * Self.stepDistance
    let distances = Array(repeating: Self.stepDistance, count: fullSteps) + (rest > .zero ? [rest] : [])
    return distances.map { up ? $0 : -$0 }
  }
}
