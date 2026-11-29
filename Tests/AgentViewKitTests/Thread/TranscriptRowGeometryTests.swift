import CoreGraphics
import Testing

@testable import AgentViewKit

/// The geometry of the virtual stack of the rows of a thread: the prefix
/// sums of the heights, the rows in a band, the rows that the stack mounts,
/// the offsets of the scrolls, and the anchor of a height correction (card
/// ^kr7cx7b).
@Suite struct TranscriptRowGeometryTests {
  /// The spacing between two rows.
  static let spacing: CGFloat = 10

  /// The heights of the rows of most tests.
  static let heights: [CGFloat] = [100, 50, 200, 30, 120]

  /// The height of the part of the list in view.
  static let viewportHeight: CGFloat = 100

  /// The row keys of `count` rows.
  ///
  /// - Parameter count: The number of rows.
  /// - Returns: `row-0`, `row-1`, and so on.
  static func rowKeys(_ count: Int) -> [String] {
    (0..<count).map { "row-\($0)" }
  }

  /// The geometry of ``heights``.
  ///
  /// - Parameter heights: The heights of the rows.
  /// - Returns: The geometry, with ``spacing``.
  static func geometry(_ heights: [CGFloat] = heights) -> TranscriptRowGeometry {
    TranscriptRowGeometry(rowKeys: rowKeys(heights.count), heights: heights, spacing: spacing)
  }

  /// A production change that fails this test: the total height adds a
  /// spacing after the last row, or it leaves out the spacing.
  @Test func theTotalHeightIsTheSumOfTheHeightsAndTheSpacings() {
    let geometry = Self.geometry()

    #expect(geometry.totalHeight == 500 + 4 * Self.spacing)
  }

  /// A production change that fails this test: a row with no height, such
  /// as the row of an agent message with no text, adds a spacing, so the
  /// thread shows a gap where it draws no row.
  @Test func aRowWithNoHeightAddsNoSpacing() {
    #expect(Self.geometry([100, 0, 50]).totalHeight == 150 + Self.spacing)
  }

  /// A production change that fails this test: a first row with no height
  /// puts a spacing above the next row.
  @Test func aFirstRowWithNoHeightPutsNoSpacingAboveTheNextRow() {
    #expect(Self.geometry([0, 50]).top(ofRow: 1) == 0)
  }

  /// A production change that fails this test: a row with no height is not
  /// at the bottom of the row before it.
  @Test func aRowWithNoHeightIsAtTheBottomOfTheRowBeforeIt() {
    #expect(Self.geometry([100, 0, 50]).top(ofRow: 1) == 100)
  }

  /// A production change that fails this test: the stack with no row has a
  /// height.
  @Test func aStackWithNoRowHasNoHeight() {
    #expect(Self.geometry([]).totalHeight == 0)
  }

  /// A production change that fails this test: the top of a row leaves out
  /// the spacing of the rows before it.
  @Test func theTopOfARowIsThePrefixSumOfTheRowsBeforeIt() {
    let geometry = Self.geometry()

    #expect(geometry.top(ofRow: 3) == 100 + 50 + 200 + 3 * Self.spacing)
  }

  /// A production change that fails this test: the band takes a row whose
  /// bottom is at the top of the band, or it leaves out the row that the
  /// bottom of the band cuts.
  @Test func theRowsInViewAreTheRowsThatMeetTheBand() {
    let geometry = Self.geometry()

    // Row 1 is from 110 to 160, row 2 from 170 to 370.
    #expect(geometry.visibleRows(offset: 160, viewportHeight: Self.viewportHeight) == 2..<3)
  }

  /// A production change that fails this test: the band at the top of the
  /// stack starts at a row after the first row.
  @Test func theRowsInViewAtTheTopStartAtTheFirstRow() {
    let geometry = Self.geometry()

    #expect(geometry.visibleRows(offset: 0, viewportHeight: Self.viewportHeight) == 0..<1)
  }

  /// A production change that fails this test: a band below the last row
  /// gives a row that is not in view.
  @Test func aBandBelowTheLastRowHasNoRow() {
    let geometry = Self.geometry()

    #expect(geometry.visibleRows(offset: 1_000, viewportHeight: Self.viewportHeight).isEmpty)
  }

  /// A production change that fails this test: the stack mounts rows above
  /// and below the rows in view. Each scroll step then costs SwiftUI work
  /// for each extra row, a flick makes the rows in batches, and the real
  /// rows of a rest stay mounted at the start of a flick (card ^kr7cx7b).
  @Test func theMountedRowsAreTheRowsInView() {
    let geometry = Self.geometry([50, 50, 50, 50, 50, 50, 50, 50])

    // Rows 3 and 4 are in view, from 180 to 290.
    let rows = geometry.mountedRows(visible: 3..<5, viewportHeight: Self.viewportHeight)

    #expect(rows == [3, 4])
  }

  /// A production change that fails this test: the stack mounts no row
  /// before the first report of the rows in view, so the first layout shows
  /// no row.
  @Test func withNoReportTheStackMountsTheRowsAtTheBottom() {
    let geometry = Self.geometry()

    // The bottom band is from 440 to 540: row 4.
    let rows = geometry.mountedRows(visible: nil, viewportHeight: Self.viewportHeight)

    #expect(rows == [4])
  }

  /// A production change that fails this test: a scroll to an item far
  /// from the rows in view does not mount the row of the item, so the
  /// scroll finds no view of that id.
  @Test func theMountedRowsHoldTheRowsAtTheOffsetOfAnItemScroll() {
    let geometry = Self.geometry([50, 50, 50, 50, 50, 50, 50, 50, 50, 50])

    let rows = geometry.mountedRows(visible: 8..<10, viewportHeight: Self.viewportHeight, itemRow: 1)

    #expect(Set([1, 2]).isSubset(of: rows))
  }

  /// A production change that fails this test: a scroll to the bottom does
  /// not mount the rows at the bottom until the next report.
  @Test func theMountedRowsHoldTheRowsAtTheBottomOfABottomScroll() {
    let geometry = Self.geometry([50, 50, 50, 50, 50, 50, 50, 50, 50, 50])

    let rows = geometry.mountedRows(visible: 0..<2, viewportHeight: Self.viewportHeight, keepsBottom: true)

    #expect(Set([8, 9]).isSubset(of: rows))
  }

  /// A production change that fails this test: a mounted row next to the
  /// rows in view leaves the stack when a height correction moves the edge
  /// of the view, and it mounts again in the next pass.
  @Test func aMountedRowInTheMarginStaysMounted() {
    let geometry = Self.geometry([50, 50, 50, 50, 50, 50, 50, 50, 50, 50])

    // Rows 6 and 7 are in view, from 360 to 470, so row 5 is one row above
    // them.
    let rows = geometry.mountedRows(visible: 6..<8, viewportHeight: Self.viewportHeight, kept: [5])

    #expect(rows.contains(5))
  }

  /// A production change that fails this test: the stack mounts a row of the
  /// margin that it did not mount before.
  @Test func aRowInTheMarginThatWasNotMountedStaysOut() {
    let geometry = Self.geometry([50, 50, 50, 50, 50, 50, 50, 50, 50, 50])

    let rows = geometry.mountedRows(visible: 6..<8, viewportHeight: Self.viewportHeight, kept: [])

    #expect(!rows.contains(5))
  }

  /// A production change that fails this test: the stack keeps each row that
  /// it mounted, so a long scroll keeps the rows far from the view.
  @Test func aMountedRowPastTheMarginLeaves() {
    let geometry = Self.geometry([50, 50, 50, 50, 50, 50, 50, 50, 50, 50])

    let rows = geometry.mountedRows(visible: 6..<8, viewportHeight: Self.viewportHeight, kept: [0])

    #expect(!rows.contains(0))
  }

  /// A production change that fails this test: the stack mounts only the
  /// rows between the bars of the thread, so the glass of a bar shows no
  /// row (card ^6fax5yx).
  @Test func theRowsUnderTheBarsMount() {
    let geometry = Self.geometry([50, 50, 50, 50, 50, 50, 50, 50, 50, 50])

    let rows = geometry.mountedRows(visible: 6..<8, shown: 4..<9, viewportHeight: Self.viewportHeight)

    #expect(rows == [4, 5, 6, 7, 8])
  }

  /// A production change that fails this test: the rows under the bars
  /// widen the margin of the kept rows, so a row out of view stays mounted,
  /// and the first scroll to the bottom of the inspector gallery screen
  /// stopped away from the bottom (card ^6fax5yx).
  @Test func aKeptRowNextToTheRowsUnderTheBarsLeaves() {
    let geometry = Self.geometry([50, 50, 50, 50, 50, 50, 50, 50, 50, 50])

    let rows = geometry.mountedRows(visible: 6..<8, shown: 5..<8, viewportHeight: Self.viewportHeight, kept: [4])

    #expect(!rows.contains(4))
  }

  /// A production change that fails this test: a kept row past the last row,
  /// such as the last row before a reset or a rollback made the transcript
  /// shorter, stays in the margin, so the window reads an entry past the end
  /// of the transcript and the app stops.
  @Test func aKeptRowPastTheLastRowLeaves() {
    let geometry = Self.geometry([50, 50, 50, 50, 50])

    let rows = geometry.mountedRows(visible: 4..<5, viewportHeight: Self.viewportHeight, kept: [5])

    #expect(!rows.contains(5))
  }

  /// A production change that fails this test: a kept row before the first
  /// row, such as a row of a page that the stack no longer shows, stays in
  /// the margin, so the window mounts a row that the layout cannot place.
  @Test func aKeptRowBeforeTheFirstRowLeaves() {
    let geometry = Self.geometry([50, 50, 50, 50, 50])

    let rows = geometry.mountedRows(visible: 0..<1, viewportHeight: Self.viewportHeight, kept: [-1])

    #expect(!rows.contains(-1))
  }

  /// A production change that fails this test: the scroll to an item does
  /// not put the top of the row at the top of the view.
  @Test func theOffsetOfAnItemScrollIsTheTopOfItsRow() {
    let geometry = Self.geometry()

    #expect(geometry.scrollOffset(toShowRow: 2, viewportHeight: Self.viewportHeight) == 170)
  }

  /// A production change that fails this test: the scroll to an item near
  /// the end goes past the end of the content.
  @Test func theOffsetOfAnItemScrollStopsAtTheBottom() {
    let geometry = Self.geometry([100, 50, 200, 30, 20])

    #expect(
      geometry.scrollOffset(toShowRow: 4, viewportHeight: Self.viewportHeight)
        == geometry.bottomOffset(viewportHeight: Self.viewportHeight))
  }

  /// A production change that fails this test: the offset of the bottom is
  /// not the end of the content less the height in view.
  @Test func theOffsetOfTheBottomIsTheEndLessTheHeightInView() {
    let geometry = Self.geometry()

    #expect(geometry.bottomOffset(viewportHeight: Self.viewportHeight) == 540 - Self.viewportHeight)
  }

  /// A production change that fails this test: a list whose content fits
  /// in view has a bottom offset below zero.
  @Test func theOffsetOfTheBottomOfAShortListIsZero() {
    let geometry = Self.geometry([20])

    #expect(geometry.bottomOffset(viewportHeight: Self.viewportHeight) == 0)
  }

  /// A production change that fails this test: a row above the anchor gets
  /// a new height, and the offset does not move by the change, so the rows
  /// in view jump.
  @Test func aCorrectionAboveTheAnchorMovesTheOffsetByTheChange() {
    let old = Self.geometry()
    let new = Self.geometry([100, 80, 200, 30, 120])

    #expect(new.anchoredOffset(200, anchorRowKey: "row-2", from: old, viewportHeight: Self.viewportHeight) == 230)
  }

  /// A production change that fails this test: a row below the anchor gets
  /// a new height, and the offset moves, so the rows in view jump.
  @Test func aCorrectionBelowTheAnchorKeepsTheOffset() {
    let old = Self.geometry()
    let new = Self.geometry([100, 50, 200, 90, 120])

    #expect(new.anchoredOffset(200, anchorRowKey: "row-2", from: old, viewportHeight: Self.viewportHeight) == 200)
  }

  /// A production change that fails this test: the anchor is the index of
  /// the row and not its key, so a new first row moves the rows in view.
  @Test func theAnchorFollowsTheKeyOfItsRow() {
    let old = Self.geometry()
    let new = TranscriptRowGeometry(
      rowKeys: ["row-new"] + Self.rowKeys(Self.heights.count), heights: [40] + Self.heights, spacing: Self.spacing)

    let offset = new.anchoredOffset(200, anchorRowKey: "row-2", from: old, viewportHeight: Self.viewportHeight)

    #expect(offset == 200 + 40 + Self.spacing)
  }

  /// A production change that fails this test: an anchored offset goes
  /// past the bottom of the new geometry. In the first layouts of a thread,
  /// the list was already at the new bottom when the stack moved it by the
  /// change above the anchor row, and the stack wrote an offset past the
  /// end of the content (card ^mbzdaw3).
  @Test func anAnchoredOffsetStopsAtTheBottom() {
    let old = Self.geometry()
    let new = Self.geometry([300, 50, 200, 30, 120])
    let bottom = new.bottomOffset(viewportHeight: Self.viewportHeight)

    #expect(new.anchoredOffset(bottom, anchorRowKey: "row-3", from: old, viewportHeight: Self.viewportHeight) == bottom)
  }

  /// A production change that fails this test: the rows at the bottom go
  /// on past a row of unknown height. Its real height can be taller than its
  /// estimate, so the rows above it can be out of view after its first
  /// layout, and their editors are made for a place that the user never
  /// sees (card ^mbzdaw3).
  @Test func theRowsAtTheBottomStopAtTheFirstRowOfUnknownHeight() {
    let geometry = Self.geometry()

    let rows = geometry.bottomRows(filling: 1_000, isKnown: [true, true, false, true, true])

    #expect(rows == 2..<5)
  }
}
