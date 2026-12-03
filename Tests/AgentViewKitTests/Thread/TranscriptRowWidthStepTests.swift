import CoreGraphics
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// One step of a width animation, such as the step of the chat when the
/// inspector of the app opens, does not compute the height of each row of a
/// long transcript again (card 01M8YAFW1WHWYHTSZPMFBH0BA6).
///
/// The user: "the inspector opening is incredibly slow". Each width step
/// dropped the published height of each row, so each row of the stack laid
/// out again, and the cache queued each row. Now a width step queues the
/// rows in view and near them, keeps the old heights as estimates, and
/// computes the far rows when the near rows of that width are done.
///
/// Each test gives a transcript of ``rowCount`` agent answers to a cache
/// with a recording measure. No test opens a window.
@MainActor @Suite struct TranscriptRowWidthStepTests {
  /// The number of rows of the transcript.
  static let rowCount = 800

  /// The positions of the rows in view: the end of the transcript.
  static let rowsInView = 795..<800

  /// The position of a row far above the rows in view.
  static let farRow = 10

  /// The most rows that one width step queues: the rows in view and
  /// ``TranscriptRowHeights/widthStepReach`` rows on each side of them.
  static var nearRowLimit: Int {
    rowsInView.count + 2 * TranscriptRowHeights.widthStepReach
  }

  /// A cache that computed each row of ``rowCount`` answers at the first
  /// width of the row height tests.
  ///
  /// - Parameter name: The name of the answer texts of the test.
  /// - Returns: The cache, the measure and the entries.
  static func computedBed(_ name: String) async -> TranscriptRowHeightOrderTests.Bed {
    let measure = RecordingTextMeasure()
    let bed = TranscriptRowHeightOrderTests.Bed(
      session: .preview(transcript: AnswerText.transcript(count: rowCount, in: name)),
      heights: TranscriptRowHeights(measure: measure, metrics: TranscriptRowMetrics.probe()), measure: measure,
      name: name)
    bed.heights.update(entries: bed.entries, width: TranscriptRowHeightsTests.width, rowsInView: rowsInView)
    await bed.heights.finishPendingHeights()
    return bed
  }

  /// A production change that fails this test: a width step queues each
  /// row of the transcript, so the worker computes 800 rows for each frame
  /// of the animation.
  @Test func aWidthStepQueuesOnlyTheRowsNearTheView() async {
    let bed = await Self.computedBed("widthStepQueue")

    bed.heights.update(entries: bed.entries, width: TranscriptRowHeightsTests.newWidth, rowsInView: Self.rowsInView)

    #expect(bed.heights.queuedRowCount <= Self.nearRowLimit)
  }

  /// A production change that fails this test: a width step drops the
  /// published height of each row, so each row of the stack lays out
  /// again with no estimate.
  @Test func aWidthStepKeepsTheHeightOfARowFarFromTheViewAsAnEstimate() async {
    let bed = await Self.computedBed("widthStepEstimate")

    bed.heights.update(entries: bed.entries, width: TranscriptRowHeightsTests.newWidth, rowsInView: Self.rowsInView)

    #expect(bed.heights.height(of: bed.rowKey(at: Self.farRow)) != nil)
  }

  /// A production change that fails this test: the old height of a far row
  /// is an exact height at the new width, so the stack places the row at
  /// a wrong height.
  @Test func aWidthStepGivesNoExactHeightOfTheOldWidth() async {
    let bed = await Self.computedBed("widthStepExact")
    let id = bed.entries[Self.farRow].id

    bed.heights.update(entries: bed.entries, width: TranscriptRowHeightsTests.newWidth, rowsInView: Self.rowsInView)

    #expect(bed.heights.height(of: id, width: TranscriptRowHeightsTests.newWidth) == nil)
  }

  /// A production change that fails this test: the cache never computes
  /// the far rows at the new width after the width settles, so a row that
  /// a later scroll reaches has no exact height.
  @Test func theFarRowsGetTheirHeightAtTheNewWidthAfterTheWidthSettles() async {
    let bed = await Self.computedBed("widthStepSettle")
    let id = bed.entries[Self.farRow].id

    bed.heights.update(entries: bed.entries, width: TranscriptRowHeightsTests.newWidth, rowsInView: Self.rowsInView)
    await bed.heights.finishPendingHeights()

    #expect(bed.heights.height(of: id, width: TranscriptRowHeightsTests.newWidth) != nil)
  }

  /// A production change that fails this test: a far row that comes into
  /// view before the width settles waits for its height until the near
  /// rows of the old view are done.
  @Test func aFarRowThatComesIntoViewAfterAWidthStepIsQueued() async {
    let bed = await Self.computedBed("widthStepScroll")
    bed.heights.update(entries: bed.entries, width: TranscriptRowHeightsTests.newWidth, rowsInView: Self.rowsInView)
    let queued = bed.heights.queuedRowCount

    bed.heights.noteRowsInView(Self.farRow..<(Self.farRow + 1))

    #expect(bed.heights.queuedRowCount > queued)
  }
}
