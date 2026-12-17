import AppKit
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The SwiftUI work of a thread with the time of each row on, while a live
/// flick moves it (card ^s1v4y7m).
///
/// The time line has no tick and no clock: a time is written one time, so
/// the line reads no date and no timer, and it evaluates no body while the
/// thread moves. The cost of the times was the form of the row: the plan of
/// the flat form did not count the time line, so no row with a time had a
/// flat form, and each row that came into view built the views of its real
/// row. The time line is now a leaf of the flat form.
@MainActor @Suite struct TranscriptTimingFlickWorkTests {
  /// The number of the turns of the flick.
  static let flickTurns = 50

  /// The number of the steps of the flick.
  static let flickSteps = 150

  /// The distance of one step of the flick, in points.
  static let flickStep: CGFloat = 40

  /// The bodies that a flick of a thread with the times on made.
  struct Work {
    /// The bodies of the static rows that the stack made.
    let rows: Int

    /// The bodies of the flat forms of the rows.
    let flatRows: Int

    /// The bodies of the items of real rows.
    let realRows: Int

    /// The bodies of the time lines of the rows.
    let lines: Int

    /// The most bodies of the time line of one row.
    let mostLinesOfOneRow: Int
  }

  /// Moves a thread with the times on up in a live flick, and counts the
  /// bodies.
  ///
  /// - Parameter name: The name of the transcript.
  /// - Returns: The counts of the flick.
  static func flick(named name: String) async throws -> Work {
    let session = SessionModel.preview(transcript: FlickTranscript.items(turns: flickTurns, in: name))
    let thread = try await MovingThread.makeCached(session: session, frames: ManualFrames(), showsTiming: true)
    thread.startMoving()
    let rowKeys = session.transcript.map(\.rowKey)
    let rowCounters = rowKeys.map(TranscriptStaticRow.counterKey(for:))
    let flatCounters = rowKeys.map(TranscriptFlatRow.counterKey(for:))
    let realCounters = rowKeys.map(ItemRow.counterKey(for:))
    let lineCounters = rowKeys.map { EntryTimingLine.counterKey(for: EntryTimingView.identifier(for: $0)) }
    BodyEvaluationCounter.reset(rowCounters + flatCounters + realCounters + lineCounters)
    for _ in 0..<flickSteps {
      thread.step(by: flickStep, isLive: true)
    }
    let total = { (keys: [String]) in keys.map(BodyEvaluationCounter.count).reduce(0, +) }
    return Work(
      rows: total(rowCounters), flatRows: total(flatCounters), realRows: total(realCounters),
      lines: total(lineCounters), mostLinesOfOneRow: lineCounters.map(BodyEvaluationCounter.count).max() ?? 0)
  }

  /// A production change that fails this test: the flat form does not count
  /// the time line, so a row with a time is no flat row and a flick builds
  /// the views of its real row. With the times on, the flick made 10 real
  /// rows and no flat row; with the times off, 13 flat rows and no real row.
  @Test func aFlickWithTimesBuildsNoRealRowForARowThatComesIn() async throws {
    let work = try await Self.flick(named: "timingFlickForm")

    try #require(work.rows > 0, "no row came in")
    #expect(work.realRows == 0)
    #expect(work.flatRows > 0)
  }

  /// A production change that fails this test: the time line reads a clock,
  /// a tick or a value of the scroll, so its body runs again for a row that
  /// stays in view. The line is one leaf of each flat row, so its body runs
  /// one time at most for each row that comes in.
  @Test func aFlickEvaluatesTheTimeLineOfARowAtMostOneTime() async throws {
    let work = try await Self.flick(named: "timingFlickLines")

    try #require(work.rows > 0, "no row came in")
    #expect(work.mostLinesOfOneRow <= 1)
    #expect(work.lines <= work.rows)
  }
}
