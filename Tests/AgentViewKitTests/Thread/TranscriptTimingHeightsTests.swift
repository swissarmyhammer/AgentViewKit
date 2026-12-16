import AppKit
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The height cache of a thread that shows the time of each row
/// (``SwiftUI/View/transcriptTiming(_:)``).
///
/// The cache stays on while the times show: the time line adds one constant
/// height to each row that has a time, and the line is part of the content
/// that the worker keeps a height for. A switch of the times measures each
/// row again one time, and a scroll measures no row, with times or without.
@MainActor @Suite(.serialized) struct TranscriptTimingHeightsTests {
  /// The number of answers of the thread of the scroll test: more than the
  /// rows in view.
  static let answerCount = 60

  /// The distance of each live step of a flick, in points.
  static let stepDistance: CGFloat = 150

  /// A production change that fails this test: the cache height of a row
  /// does not count the time line, or counts it with another height than
  /// the mounted line, so a static row with a time has another height than
  /// its real row.
  @Test(arguments: TranscriptRowHeightBed.widths)
  func theCachedHeightOfARowWithATimeIsTheMountedHeight(width: CGFloat) async throws {
    let entry = try TranscriptRowHeightBed.entry([.agent("The checkout tests pass.")])
    try await TranscriptRowHeightBed.expectCachedHeightMatchesTheMountedRow(
      entry, width: width, tolerance: TranscriptRowHeightBed.tolerance, showsTiming: true)
  }

  /// A production change that fails this test: a switch of the times makes
  /// no new height, so a row has the height of the other state, or makes
  /// the worker measure a row more than one time.
  @Test func aSwitchOfTheTimesMeasuresEachRowOneTime() async throws {
    let session = SessionModel.preview(transcript: AnswerText.transcript(count: 12, in: "timingSwitch"))
    let heights = TranscriptRowHeights(metrics: TranscriptRowMetrics.probe(), expandedBlocks: ExpandedBlocksStore())
    heights.update(entries: session.transcript, width: 480, rowsInView: 0..<3)
    await heights.finishPendingHeights()
    let withoutTimes = try #require(heights.height(of: session.transcript[0].rowKey))

    let before = await heights.measureCount()
    heights.noteTiming(true)
    await heights.finishPendingHeights()
    let afterOn = await heights.measureCount()
    heights.noteTiming(true)
    await heights.finishPendingHeights()
    let afterSecondOn = await heights.measureCount()

    #expect(afterOn - before == session.transcript.count)
    #expect(afterSecondOn == afterOn)
    #expect(try #require(heights.height(of: session.transcript[0].rowKey)) > withoutTimes)
  }

  /// A production change that fails this test: with the times on, the rows
  /// do not have the cache, or the cache measures a row again on a scroll,
  /// so a flick measures more rows with times than without.
  @Test func aScrollMeasuresTheSameRowsWithTimesAsWithout() async throws {
    var counts: [Bool: Int] = [:]
    for showsTiming in [false, true] {
      let session = SessionModel.preview(
        transcript: AnswerText.transcript(count: Self.answerCount, in: "timingScroll\(showsTiming)"))
      let thread = try await MovingThread.makeCached(session: session, frames: ManualFrames(), showsTiming: showsTiming)
      let cache = try #require(thread.heights.cache, "the list has no height cache")
      let before = await cache.measureCount()
      Self.flick(thread, up: true)
      Self.flick(thread, up: false)
      await cache.finishPendingHeights()
      counts[showsTiming] = await cache.measureCount() - before
    }

    #expect(counts[true] == counts[false], "with times \(String(describing: counts[true])), without \(String(describing: counts[false]))")
  }

  /// Moves the list in one live flick to its top or to its bottom, and
  /// brings the rows to rest.
  ///
  /// - Parameters:
  ///   - thread: The list.
  ///   - up: Whether the flick goes to the top.
  static func flick(_ thread: MovingThread, up: Bool) {
    thread.startMoving()
    let clip = thread.scrollView.contentView
    let bottom = max((thread.scrollView.documentView?.frame.height ?? .zero) - clip.bounds.height, .zero)
    while true {
      let offset = clip.bounds.origin.y
      let remaining = up ? offset : bottom - offset
      guard remaining > .zero else { break }
      let distance = min(stepDistance, remaining)
      thread.step(by: up ? distance : -distance, isLive: true)
      thread.settle()
    }
    thread.stopMoving()
  }
}
