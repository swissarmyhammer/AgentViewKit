import EditorStyle
import FoundationModelsACPClient
import SwiftUI
import Synchronization

/// The geometry of the shown rows of a thread, and the position in the
/// transcript of the first shown row (``TranscriptRowStack``).
nonisolated struct TranscriptStackGeometry: Equatable, Sendable {
  /// The position in the transcript of the first shown row.
  let firstPosition: Int

  /// The geometry of the shown rows.
  let rows: TranscriptRowGeometry

  /// Whether each shown row, in the order of ``rows``, had the height of
  /// its own layout when the stack computed the geometry: a row in the
  /// stack at the same width. A row that was not laid out has a height from
  /// the cache or an estimate, and its first layout can change it.
  let isLaidOut: [Bool]

  /// Whether the height of each shown row, in the order of ``rows``, was
  /// known when the stack computed the geometry, and not an estimate
  /// (``TranscriptElementHeights/isKnown(_:width:source:)``).
  let isKnown: [Bool]

  /// The kinds of the hidden entries of the geometry
  /// (``SwiftUI/View/hiddenTranscriptEntries(_:)``). The positions of the
  /// geometry are positions in the transcript with no entry of these kinds,
  /// so the window shows the rows of the geometry with the same set, and
  /// the stack can tell a change of the set from a change of the heights.
  let hidden: Set<TranscriptEntryKind>

  /// Makes the geometry of the shown rows.
  ///
  /// - Parameters:
  ///   - firstPosition: The position in the transcript of the first shown
  ///     row.
  ///   - rows: The geometry of the shown rows.
  ///   - isLaidOut: Whether each shown row had the height of its own
  ///     layout, in the order of `rows`.
  ///   - isKnown: Whether the height of each shown row was known, in the
  ///     order of `rows`.
  ///   - hidden: The kinds of the hidden entries. The default hides no
  ///     entry.
  init(
    firstPosition: Int, rows: TranscriptRowGeometry, isLaidOut: [Bool], isKnown: [Bool],
    hidden: Set<TranscriptEntryKind> = []
  ) {
    precondition(rows.count == isLaidOut.count, "each row has one layout state")
    precondition(rows.count == isKnown.count, "each row has one height state")
    self.firstPosition = firstPosition
    self.rows = rows
    self.isLaidOut = isLaidOut
    self.isKnown = isKnown
    self.hidden = hidden
  }

  /// The row key of the anchor of a height change: the first row in view
  /// that was laid out (``isLaidOut``), or the first row in view when no
  /// row in view was laid out.
  ///
  /// The stack keeps the anchor at its place when the heights change. A
  /// row that comes into view at the top of a scroll up has a height that
  /// is not the height of its layout. With that row as the anchor, its new
  /// height moved each row in view below it (card ^dwybk4c).
  ///
  /// - Parameter visible: The positions in the transcript of the rows in
  ///   view.
  /// - Returns: The row key, or `nil` when no row in view is shown.
  func anchorRowKey(visible: Range<Int>) -> String? {
    let laidOut = visible.first { position in
      let index = index(ofPosition: position)
      return isLaidOut.indices.contains(index) && isLaidOut[index]
    }
    return rowKey(atPosition: laidOut ?? visible.lowerBound)
  }

  /// The index in ``rows`` of the row at a position of the transcript.
  ///
  /// - Parameter position: The position in the transcript.
  /// - Returns: The index, which can be outside the shown rows.
  func index(ofPosition position: Int) -> Int {
    position - firstPosition
  }

  /// The position in the transcript of the row at an index of ``rows``.
  ///
  /// - Parameter index: The index in ``rows``.
  /// - Returns: The position, which can be outside the shown rows.
  func position(ofIndex index: Int) -> Int {
    index + firstPosition
  }

  /// The indices in ``rows`` of a range of positions of the transcript.
  ///
  /// - Parameter positions: The positions in the transcript.
  /// - Returns: The indices, which can be outside the shown rows.
  func indices(ofPositions positions: Range<Int>) -> Range<Int> {
    index(ofPosition: positions.lowerBound)..<index(ofPosition: positions.upperBound)
  }

  /// The positions in the transcript of a range of indices of ``rows``.
  ///
  /// - Parameter indices: The indices in ``rows``.
  /// - Returns: The positions, which can be outside the shown rows.
  func positions(ofRows indices: Range<Int>) -> Range<Int> {
    position(ofIndex: indices.lowerBound)..<position(ofIndex: indices.upperBound)
  }

  /// The row key of the row at a position of the transcript.
  ///
  /// - Parameter position: The position in the transcript.
  /// - Returns: The row key, or `nil` when the row is not shown.
  func rowKey(atPosition position: Int) -> String? {
    let index = index(ofPosition: position)
    return rows.rowKeys.indices.contains(index) ? rows.rowKeys[index] : nil
  }
}

/// The heights of the parts of the list of a thread under its bars: the
/// top and the bottom content insets of its scroll view
/// (``TranscriptRowStack``, card ^6fax5yx).
///
/// In an ``AgentThreadView``, the list goes on under the header and under
/// the composer, and the scroll view gives the heights of the bars as its
/// content insets. The bounds of the scroll view leave out those parts, but
/// the glass of each bar shows the rows under it.
nonisolated struct TranscriptScrollInsets: Equatable, Sendable {
  /// The insets of a list with no bars.
  static let zero = TranscriptScrollInsets(top: .zero, bottom: .zero)

  /// The height of the part under the top bar, in points.
  let top: CGFloat

  /// The height of the part under the bottom bar, in points.
  let bottom: CGFloat
}

/// The heights of the parts of the list of a thread under its bars, which
/// the window of the virtual stack reads (``TranscriptRowWindow``).
///
/// The list writes the value from its scroll geometry. Only the body of the
/// window reads it, so a change evaluates only the window, and not the list
/// or the stack. An evaluation of the list in the first layout passes of a
/// thread, when the bars get their heights, moved the first scroll to the
/// bottom away from the bottom in the inspector gallery screen
/// (card ^6fax5yx).
@MainActor @Observable final class TranscriptScrollInsetsModel {
  /// The heights of the parts under the bars.
  var value = TranscriptScrollInsets.zero

  /// Makes a model of a list with no bars.
  init() {}
}

/// The rows in view of the virtual stack of a thread, and the height of the
/// part in view (``TranscriptRowStack``).
///
/// The window of the stack reads the value from its geometry on each frame
/// of a scroll, and keeps it in its record (``TranscriptViewportRecord``)
/// with no action of SwiftUI. The value changes on each frame of a scroll,
/// but the window evaluates its body only when the value needs a row that
/// it did not mount (``TranscriptMountPlan``).
nonisolated struct TranscriptViewport: Equatable, Sendable {
  /// The positions in the transcript of the rows in view between the bars
  /// of the list: the rows in the bounds of the scroll view.
  let visible: Range<Int>

  /// The positions in the transcript of the rows that show: the rows in
  /// view between the bars, and the rows under the bars
  /// (``TranscriptScrollInsets``).
  let shown: Range<Int>

  /// The height of the part in view between the bars.
  let height: CGFloat

  /// The distance from the top of the first row in view down to the top of
  /// the part in view, in points, or zero when no row is in view.
  ///
  /// A scroll inside a row taller than the part in view keeps the same rows
  /// in view, but it changes this distance, so the report knows the
  /// direction of the move (``movesDown(from:)``). A height change above the
  /// first row in view moves that row and the offset by the same distance,
  /// so it does not change this distance.
  let firstRowDepth: CGFloat

  /// The offset of the top of the part in view between the bars, in the
  /// coordinates of the stack. The stack keeps the offset that it writes
  /// after a height change at most at the bottom of the new geometry
  /// (``TranscriptRowGeometry/anchoredOffset(_:anchorRowKey:from:viewportHeight:)``).
  let offset: CGFloat

  /// The height of the part under the top bar, in points. In the start of
  /// the list, the window mounts the rows at the bottom under that bar too
  /// (``TranscriptMountPlan/startsAtBottom``).
  let topInset: CGFloat

  /// Reads the value from the part in view of the stack.
  ///
  /// - Parameters:
  ///   - bounds: The bounds of the scroll view, in the coordinates of the
  ///     stack. They leave out the parts under the bars.
  ///   - insets: The heights of the parts under the bars.
  ///   - geometry: The geometry of the shown rows.
  init(bounds: CGRect, insets: TranscriptScrollInsets, geometry: TranscriptStackGeometry) {
    let rows = geometry.rows.visibleRows(offset: bounds.minY, viewportHeight: bounds.height)
    let shownRows = geometry.rows.rows(from: bounds.minY - insets.top, to: bounds.maxY + insets.bottom)
    visible = geometry.positions(ofRows: rows)
    shown = geometry.positions(ofRows: shownRows)
    height = bounds.height
    offset = bounds.minY
    topInset = insets.top
    firstRowDepth =
      geometry.rows.heights.indices.contains(rows.lowerBound)
      ? bounds.minY - geometry.rows.top(ofRow: rows.lowerBound) : .zero
  }

  /// Whether the rows in view moved down the transcript from an older
  /// report to this one: `true` for a move down, `false` for a move up,
  /// and `nil` when the rows in view did not move.
  ///
  /// With the same first row in view, the change of ``firstRowDepth`` gives
  /// the direction. Thus a flick that starts in a row taller than the part
  /// in view knows its direction from its first step, and the window mounts
  /// the lead row of the flick, and not the lead row of an older move
  /// (card ^dwybk4c).
  ///
  /// - Parameter old: The older report.
  /// - Returns: The direction of the move, or `nil`.
  func movesDown(from old: TranscriptViewport) -> Bool? {
    if visible.lowerBound != old.visible.lowerBound {
      return visible.lowerBound > old.visible.lowerBound
    }
    if firstRowDepth != old.firstRowDepth {
      return firstRowDepth > old.firstRowDepth
    }
    guard visible.upperBound != old.visible.upperBound else { return nil }
    return visible.upperBound > old.visible.upperBound
  }

  /// The position of the lead row of a motion: the row next to the shown
  /// rows in the direction of the motion.
  ///
  /// - Parameters:
  ///   - movesDown: Whether the motion goes down the transcript.
  ///   - positions: The positions of the rows of the transcript that the
  ///     stack shows.
  /// - Returns: The position, or `nil` when no row is past the shown rows
  ///   in that direction.
  func leadPosition(movesDown: Bool, in positions: Range<Int>) -> Int? {
    let lead = movesDown ? shown.upperBound : shown.lowerBound - 1
    return positions.contains(lead) ? lead : nil
  }
}

/// The latest scroll offset of the list of a thread, which the virtual stack
/// reads when it keeps the rows in view at their place
/// (``TranscriptRowStack``).
///
/// The value is not observable: the list writes it on each frame of a
/// scroll, in the transform of its scroll geometry (``record(_:)``), and no
/// body reads it.
///
/// The offset is in the coordinates of a point of the scroll position
/// (`ScrollPosition.scrollTo(y:)`), which the stack writes. Those
/// coordinates start below the top content inset of the scroll view: the
/// content offset less that inset (``positionY(contentOffsetY:topInset:)``).
/// In an ``AgentThreadView``, the top inset is the height of the header. A
/// write of the content offset moved the list up by that height, the move
/// brought new rows under the header, and their heights moved the list
/// again, up to the top of the transcript (card ^6fax5yx).
@MainActor final class TranscriptScrollOffset {
  /// The vertical offset of the list, in points, in the coordinates of a
  /// point of the scroll position.
  var y: CGFloat = .zero

  /// The vertical offset of a scroll geometry in the coordinates of a
  /// point of the scroll position.
  ///
  /// - Parameters:
  ///   - contentOffsetY: The vertical content offset of the scroll view.
  ///     It is minus the top inset when the top of the content is in view
  ///     below the top bar.
  ///   - topInset: The top content inset of the scroll view.
  /// - Returns: The offset that `ScrollPosition.scrollTo(y:)` takes to put
  ///   the list at the same place.
  nonisolated static func positionY(contentOffsetY: CGFloat, topInset: CGFloat) -> CGFloat {
    contentOffsetY + topInset
  }

  /// Makes an offset of zero.
  init() {}

  /// Records the offset of a scroll geometry, in the coordinates of a
  /// point of the scroll position (``positionY(contentOffsetY:topInset:)``).
  ///
  /// The list calls it in the transform of its scroll geometry, so a frame
  /// of a scroll writes the offset with no action of SwiftUI.
  ///
  /// - Parameter geometry: The scroll geometry of the list.
  func record(_ geometry: ScrollGeometry) {
    y = Self.positionY(contentOffsetY: geometry.contentOffset.y, topInset: geometry.contentInsets.top)
  }
}

/// The index of a row in the virtual stack of a thread
/// (``TranscriptStackLayout``).
private nonisolated struct TranscriptRowIndexKey: LayoutValueKey {
  static let defaultValue = 0
}

/// Places the mounted rows of a thread at their known tops, and has the
/// exact height of all the shown rows (card ^kr7cx7b).
///
/// The layout does not measure a row to place it. It proposes the width of
/// the stack and no height to each row, so each row takes its own height.
/// The record of the elements (``TranscriptElementHeights``) gives that
/// height to the geometry, and a row whose height was not known moves the
/// rows after it in the next pass.
///
/// The stack has no alignment guide of its own (``GuidelessLayout``). The
/// scroll view asks for the guides of its content on each layout pass (for
/// its `.alignment` scroll anchor), and the default guides measure each
/// mounted row again. In the flick trace, that cost was about 12 % of the
/// main thread (card ^kr7cx7b).
struct TranscriptStackLayout: GuidelessLayout {
  /// The geometry of the shown rows.
  let geometry: TranscriptRowGeometry

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    CGSize(width: proposal.width ?? .zero, height: geometry.totalHeight)
  }

  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    for subview in subviews {
      let index = subview[TranscriptRowIndexKey.self]
      guard geometry.heights.indices.contains(index) else { continue }
      subview.place(
        at: CGPoint(x: bounds.minX, y: bounds.minY + geometry.top(ofRow: index)), anchor: .topLeading,
        proposal: ProposedViewSize(width: bounds.width, height: nil))
    }
  }
}

extension View {
  /// Gives the view the index of its row in the virtual stack of a thread.
  ///
  /// - Parameter index: The index of the row in the shown rows.
  /// - Returns: The view with the index as its layout value.
  fileprivate func transcriptRowIndex(_ index: Int) -> some View {
    layoutValue(key: TranscriptRowIndexKey.self, value: index)
  }
}

/// The virtual stack of the shown rows of a ``ConversationView`` (card
/// ^kr7cx7b, spike ^fa3j934).
///
/// One custom layout (``TranscriptStackLayout``) places the rows. Its height
/// is the exact sum of the heights of the shown rows and the spacings
/// (``TranscriptRowGeometry``), and it mounts only the rows in view (with
/// the rows under the bars of the thread, ``TranscriptScrollInsets``), a
/// margin of the rows that it mounted before, and the rows at the end of a
/// scroll of the list that did not end
/// (``TranscriptRowGeometry/mountedRows(visible:shown:viewportHeight:itemRow:keepsBottom:kept:)``).
/// The height of each row comes from ``TranscriptElementHeights``.
///
/// The stack computes the geometry, and its window (``TranscriptRowWindow``)
/// mounts the rows. The window evaluates its body only when the rows in
/// view need a row that it did not mount (``TranscriptMountPlan``), so a
/// scroll step that mounts no row evaluates no body and runs no action of
/// SwiftUI, and the stack does not read the height of each row again.
///
/// When the heights change, such as when a row gets its first layout or
/// the cache of the rows computes a row, and the change moves the anchor
/// row (the first row in view that was laid out,
/// ``TranscriptStackGeometry/anchorRowKey(visible:)``), the stack first lays
/// out the old geometry, and then it takes the new geometry and moves the
/// offset in one step, so that the anchor row stays at its place
/// (``TranscriptRowGeometry/anchoredOffset(_:anchorRowKey:from:)``). The
/// stack does not move the offset in the start of the list (its first
/// layouts, ``TranscriptMountPlan/startsAtBottom``), while the list follows
/// the bottom (the bottom anchor of the list keeps the end in view), while
/// the scroll position keeps an edge, or while a scroll to an item or to
/// the bottom did not end. The new offset stops at the bottom of the new
/// geometry. A change of the shown rows, such as an append or a new page,
/// takes the new geometry at once.
struct TranscriptRowStack: View {
  /// The session model whose transcript the stack shows.
  let session: SessionModel

  /// The number of the last entries that the stack shows.
  let shownCount: Int

  /// The status lines of the modelChanged notices.
  let placements: ModelChangePlacements

  /// Whether the rows move in a live motion of the user: a row that the
  /// stack makes then waits in the queue of the rows from its start.
  let entersWhileMoving: Bool

  /// Whether the user moves the rows: the elements take no hit test
  /// (``TranscriptRowsHitTest``).
  let rowsMoveLive: Bool

  /// The position in the transcript of the item of a scroll to an item
  /// that did not end, or `nil`.
  let itemPosition: Int?

  /// Whether a scroll to the bottom did not end: the stack mounts the rows
  /// at the bottom.
  let keepsBottom: Bool

  /// Whether the list is in its start, before its first scroll to the
  /// bottom: the window mounts only the rows at the bottom, and the stack
  /// does not move the offset (``TranscriptMountPlan/startsAtBottom``).
  let startsAtBottom: Bool

  /// The manager of the scroll position of the list.
  let anchors: ScrollAnchorManager

  /// The scroll position of the list. The stack writes it only to keep
  /// the rows in view at their place after a height change.
  let position: ConversationScrollPosition

  /// The latest scroll offset of the list.
  let scrollOffset: TranscriptScrollOffset

  /// The heights of the parts of the list under its bars: the window
  /// mounts the rows there too.
  let insets: TranscriptScrollInsetsModel

  /// The heights of the static rows of the thread: a source of the heights
  /// of the rows. The stack feeds them with its width
  /// (``TranscriptRowHeightsFeed``).
  let rowHeights: TranscriptStaticRowHeights

  /// The prefix of the ``BodyEvaluationCounter`` key of the reads of the
  /// row heights of the stack of a session.
  static let heightReadCounterKeyPrefix = "transcript-stack-height-read-"

  /// The ``BodyEvaluationCounter`` key of the reads of the row heights of
  /// the stack of a session: one count for each row whose height the stack
  /// reads when it computes its geometry.
  ///
  /// - Parameter session: The session of the stack.
  /// - Returns: The key.
  static func heightReadCounterKey(for session: SessionModel) -> String {
    BodyEvaluationKey.make(prefix: heightReadCounterKeyPrefix, object: session)
  }

  @Environment(\.editorStyle) private var editorStyle

  /// The kinds of the entries that the thread hides
  /// (``SwiftUI/View/hiddenTranscriptEntries(_:)``). A hidden entry has no
  /// element and no spacing.
  @Environment(\.hiddenTranscriptEntries) private var hiddenEntries

  /// The heights of the layouts of the elements.
  @State private var elements = TranscriptElementHeights()

  /// The geometry that the stack laid out, or `nil` before the first one.
  @State private var applied: TranscriptStackGeometry?

  /// The rows in view at the last report of the window. The stack reads it
  /// only when the heights change, so it is not observable.
  @State private var viewport = TranscriptViewportRecord()

  /// The width of the stack, or zero before its first layout.
  @State private var width: CGFloat = .zero

  /// The heights of the rows of the last geometry, so a change reads again
  /// only the rows whose height can change (card 01M8YQETVV54385M9RPD8P88RT).
  @State private var rowMemo = TranscriptStackRowMemo()

  var body: some View {
    let transcript = session.transcript.hiding(hiddenEntries)
    let metrics = metrics
    let target = targetGeometry(of: transcript, metrics: metrics)
    TranscriptRowWindow(
      session: session, geometry: shownGeometry(target), placements: placements,
      entersWhileMoving: entersWhileMoving, rowsMoveLive: rowsMoveLive, itemPosition: itemPosition,
      keepsBottom: keepsBottom, startsAtBottom: startsAtBottom, insets: insets, elements: elements, metrics: metrics,
      rowHeights: rowHeights,
      viewportRecord: viewport)
    .modifier(TranscriptRowHeightsFeed(heights: rowHeights, session: session))
    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    .onChange(of: target, initial: true) { apply(target) }
  }

  /// The lengths of the elements: the spacing of the list, and the row
  /// padding of the style below the last element.
  private var metrics: TranscriptElementMetrics {
    TranscriptElementMetrics(spacing: editorStyle.tile.margin, bottomPadding: editorStyle.rowPadding)
  }

  /// The geometry of the shown rows from the heights that are known now.
  ///
  /// The body reads the count of the records of the elements and the
  /// journal of the cache of the rows, so a new height evaluates it again.
  /// It reads again only the rows whose height can change
  /// (``TranscriptStackRowMemo``): a width step does not read the height of
  /// each row (card 01M8YQETVV54385M9RPD8P88RT).
  ///
  /// The stack shows at most each entry of the transcript. The stack reads
  /// the transcript itself, and ``shownCount`` comes from the list, so a
  /// change that makes the transcript shorter, such as the reset of a
  /// replay, can evaluate the stack before the list gives the new count.
  ///
  /// - Parameters:
  ///   - transcript: The transcript of the session.
  ///   - metrics: The lengths of the elements.
  /// - Returns: The geometry.
  private func targetGeometry(
    of transcript: [TranscriptEntry], metrics: TranscriptElementMetrics
  ) -> TranscriptStackGeometry {
    _ = elements.revision
    let first = transcript.count - min(shownCount, transcript.count)
    let rowKeys = transcript[first...].map(\.rowKey)
    let shape = TranscriptStackRowMemo.Shape(
      rowKeys: rowKeys, placements: placements, metrics: metrics, cache: rowHeights.cache.map(ObjectIdentifier.init))
    let width = width
    let read = rowMemo.rows(shape: shape, width: width, elements: elements, source: rowHeights) { index in
      #if DEBUG
        BodyEvaluationCounter.note(Self.heightReadCounterKey(for: session))
      #endif
      let position = first + index
      let id = transcript[position].id
      let shape = TranscriptElementShape(
        id: id, lineCount: placements.lines(at: .after(id)).count, isLast: position == transcript.count - 1)
      return TranscriptStackRowMemo.Row(
        height: elements.height(of: shape, width: width, source: rowHeights, metrics: metrics),
        isLaidOut: elements.isLaidOut(id, width: width),
        isKnown: elements.isKnown(id, width: width, source: rowHeights))
    }
    let rows = TranscriptRowGeometry(rowKeys: rowKeys, heights: read.heights, spacing: metrics.spacing)
    return TranscriptStackGeometry(
      firstPosition: first, rows: rows, isLaidOut: read.isLaidOut, isKnown: read.isKnown, hidden: hiddenEntries)
  }

  /// The geometry to lay out: the geometry that the stack laid out last,
  /// when the change to `target` moves the anchor row
  /// (``anchoredOffset(from:to:)``) and the two have the same rows, else
  /// `target`.
  ///
  /// Only a change that moves the anchor row waits one pass, so the
  /// new geometry and the new offset come in one step. Each other change,
  /// such as a new height of the last row while the list follows the
  /// bottom, is laid out at once, so no row draws past its place for a
  /// pass. The body reads no state of the scroll position here, so a change
  /// of the pin state or of the position does not evaluate the stack and
  /// compute its geometry again.
  ///
  /// - Parameter target: The geometry from the heights that are known now.
  /// - Returns: The geometry.
  private func shownGeometry(_ target: TranscriptStackGeometry) -> TranscriptStackGeometry {
    guard let applied, applied != target, applied.firstPosition == target.firstPosition,
      applied.rows.rowKeys == target.rows.rowKeys, anchoredOffset(from: applied, to: target) != nil
    else { return target }
    return applied
  }

  /// Takes a new geometry, and moves the offset so the anchor row stays at
  /// its place, when the stack keeps the rows in view
  /// (``keepsRowsInView``).
  ///
  /// A change of the hidden entry kinds moves no offset. It can remove the
  /// rows of most of the content, and the scroll view then clamps the old
  /// offset to the new end before it applies a new offset. The list keeps
  /// its scroll anchor for that change itself: it jumps to the first row in
  /// view that stays (``ConversationView``).
  ///
  /// - Parameter new: The new geometry.
  private func apply(_ new: TranscriptStackGeometry) {
    let old = applied
    applied = new
    guard let old, old.hidden == new.hidden, let offset = anchoredOffset(from: old, to: new), keepsRowsInView
    else { return }
    scrollOffset.y = offset
    position.value.scrollTo(y: offset)
  }

  /// The offset that keeps the anchor row at its place after a change of
  /// the geometry, when the change moves that row. The anchor row is the
  /// first row in view that was laid out in the old geometry
  /// (``TranscriptStackGeometry/anchorRowKey(visible:)``).
  ///
  /// The move comes from the offset of the last report, in the coordinates
  /// of the stack, and it stops at the bottom of the new geometry
  /// (``TranscriptRowGeometry/anchoredOffset(_:anchorRowKey:from:viewportHeight:)``).
  /// The new offset is the latest offset of the list moved by that move, in
  /// the coordinates of the scroll position.
  ///
  /// - Parameters:
  ///   - old: The geometry before the change.
  ///   - new: The geometry after the change.
  /// - Returns: The new offset, or `nil` when the change does not move the
  ///   anchor row.
  private func anchoredOffset(from old: TranscriptStackGeometry, to new: TranscriptStackGeometry) -> CGFloat? {
    guard let report = viewport.value, let key = old.anchorRowKey(visible: report.visible) else {
      return nil
    }
    let anchored = new.rows.anchoredOffset(
      report.offset, anchorRowKey: key, from: old.rows, viewportHeight: report.height)
    let move = anchored - report.offset
    return move == .zero ? nil : scrollOffset.y + move
  }

  /// Whether the stack moves the offset after a change of the heights: the
  /// list is not in its start, it does not follow the bottom, no scroll to
  /// an item or to the bottom waits, and the scroll position keeps no edge.
  ///
  /// A view id that the position keeps after its scroll ended, such as the
  /// last row of the first scroll to the bottom after the list moved away,
  /// does not stop the move: SwiftUI does not apply that id again, and the
  /// new offset keeps the rows in view at their place in the same way.
  private var keepsRowsInView: Bool {
    let follows = anchors.isPinnedToBottom && anchors.anchorID == nil
    return !startsAtBottom && !follows && itemPosition == nil && !keepsBottom && position.value.edge == nil
  }
}

/// The mounted rows of the virtual stack of a thread: the rows near the
/// part in view, in the layout of the stack (``TranscriptRowStack``, card
/// ^kr7cx7b).
///
/// Each element of the `ForEach` is one ``TranscriptRowElement`` with the id
/// of its entry and the row key as its scroll target id, in the order of
/// the transcript. Thus the row identity, the scroll targets, the reports of
/// the rows in view and the reading order are the same as in a stack of all
/// the rows. A row that leaves the window loses the state of its views, so
/// each state that must stay is in the models of the thread.
///
/// The rows in view are state of the window, and not of the stack, so a
/// change of the rows in view does not compute the geometry of the stack
/// again.
struct TranscriptRowWindow: View {
  /// The session model whose transcript the window shows.
  let session: SessionModel

  /// The geometry that the stack lays out.
  let geometry: TranscriptStackGeometry

  /// The status lines of the modelChanged notices.
  let placements: ModelChangePlacements

  /// Whether the rows move in a live motion of the user: a row that the
  /// window makes then waits in the queue of the rows from its start.
  let entersWhileMoving: Bool

  /// Whether the user moves the rows: the elements take no hit test
  /// (``TranscriptRowsHitTest``).
  let rowsMoveLive: Bool

  /// The position in the transcript of the item of a scroll to an item
  /// that did not end, or `nil`.
  let itemPosition: Int?

  /// Whether a scroll to the bottom did not end: the window mounts the
  /// rows at the bottom.
  let keepsBottom: Bool

  /// Whether the list is in its start: the window mounts only the rows at
  /// the bottom (``TranscriptMountPlan/startsAtBottom``).
  let startsAtBottom: Bool

  /// The heights of the parts of the list under its bars: the window
  /// mounts the rows there too (``TranscriptViewport/shown``).
  let insets: TranscriptScrollInsetsModel

  /// The heights of the layouts of the elements, which each element feeds.
  let elements: TranscriptElementHeights

  /// The lengths of the elements.
  let metrics: TranscriptElementMetrics

  /// The heights of the static rows of the thread.
  let rowHeights: TranscriptStaticRowHeights

  /// The record of the rows in view that the stack reads.
  let viewportRecord: TranscriptViewportRecord

  /// The prefix of the ``BodyEvaluationCounter`` key of the window of the
  /// stack of a session.
  static let counterKeyPrefix = "transcript-stack-window-"

  /// The ``BodyEvaluationCounter`` key of the window of the stack of a
  /// session: one evaluation of the window makes the `ForEach` of its rows
  /// again.
  ///
  /// - Parameter session: The session of the stack.
  /// - Returns: The key.
  static func counterKey(for session: SessionModel) -> String {
    BodyEvaluationKey.make(prefix: counterKeyPrefix, object: session)
  }

  /// The prefix of the ``BodyEvaluationCounter`` key of the reports of the
  /// window of the stack of a session.
  static let reportCounterKeyPrefix = "transcript-stack-report-"

  /// The ``BodyEvaluationCounter`` key of the reports of the window of the
  /// stack of a session: one count for each action that SwiftUI runs to
  /// give the window a new report of the rows in view.
  ///
  /// - Parameter session: The session of the stack.
  /// - Returns: The key.
  static func reportCounterKey(for session: SessionModel) -> String {
    BodyEvaluationKey.make(prefix: reportCounterKeyPrefix, object: session)
  }

  /// The count of the reports that needed a row that the window did not
  /// mount. The body reads it, so only such a report evaluates the body.
  @State private var mountRequests = 0

  /// The positions of the rows that the window mounted at its last body.
  @State private var mounted = TranscriptMountedRows()

  var body: some View {
    #if DEBUG
      let _ = BodyEvaluationCounter.note(Self.counterKey(for: session))
    #endif
    // The body reads the count, so a report that needs a row evaluates it.
    let _ = mountRequests
    let geometry = geometry
    // The window shows the entries of the hidden set of its geometry, so
    // the positions of the geometry and of the slots agree.
    let transcript = session.transcript.hiding(geometry.hidden)
    let plan = TranscriptMountPlan(
      geometry: geometry, itemPosition: itemPosition, keepsBottom: keepsBottom, leadsMotion: rowsMoveLive,
      startsAtBottom: startsAtBottom)
    let record = viewportRecord
    let positions = mountedPositions(plan: plan)
    // The window reads the transcript itself, and the geometry comes from
    // the stack, so a shorter transcript can come before its geometry.
    let slots = positions.filter(transcript.indices.contains).map {
      TranscriptRowSlot(position: $0, entry: transcript[$0])
    }
    let entersWhileMoving = entersWhileMoving
    let elements = elements
    let metrics = metrics
    let rowHeights = rowHeights
    // The body reads the insets, so a new height of a bar reads the rows
    // in view again.
    let insets = insets.value
    TranscriptStackLayout(geometry: geometry.rows) {
      ForEach(slots) { slot in
        let lines = placements.lines(at: .after(slot.id))
        let shape = TranscriptElementShape(
          id: slot.id, lineCount: lines.count, isLast: slot.position == transcript.count - 1)
        TranscriptRowElement(slot: slot, isLast: shape.isLast, lines: lines, entersWhileMoving: entersWhileMoving)
          .equatable()
          .modifier(TranscriptRowsHitTest(rowsMoveLive: rowsMoveLive))
          .onGeometryChange(for: CGSize.self) { $0.size } action: { size in
            elements.record(
              height: size.height, width: size.width, for: shape, metrics: metrics, source: rowHeights)
          }
          .onDisappear { elements.noteGone(slot.id) }
          .transcriptRowIndex(geometry.index(ofPosition: slot.position))
          .id(slot.entry.rowKey)
      }
    }
    .scrollTargetLayout()
    .onGeometryChange(for: [Int].self) { [insets] proxy in
      // The record keeps each report, with no action of SwiftUI. Only the
      // rows to mount are the value of the change.
      let report = proxy.bounds(of: .scrollView).map {
        TranscriptViewport(bounds: $0, insets: insets, geometry: geometry)
      }
      record.note(report)
      return plan.rowsToMount(report: report, movesDown: record.movesDown, mounted: positions)
    } action: { rowsToMount in
      noteRowsToMount(rowsToMount)
    }
  }

  /// The positions in the transcript of the rows that the window mounts
  /// (``TranscriptMountPlan/positions(report:movesDown:kept:)``), from the
  /// latest report of the rows in view.
  ///
  /// The body records the positions (``mounted``), so a row that the window
  /// mounted stays mounted in a margin of rows
  /// (``TranscriptRowGeometry/keptRowMargin``): a height correction does
  /// not make a real row and its editors again.
  ///
  /// - Parameter plan: The plan of the mounted rows of the body.
  /// - Returns: The positions, in order.
  private func mountedPositions(plan: TranscriptMountPlan) -> [Int] {
    let positions = plan.positions(
      report: viewportRecord.value, movesDown: viewportRecord.movesDown, kept: mounted.positions)
    mounted.positions = positions
    return positions
  }

  /// Evaluates the body when a report of the rows in view needs a row that
  /// the window did not mount: a row in view, or the lead row of a live
  /// motion (``TranscriptMountPlan/leadPosition(report:movesDown:)``).
  ///
  /// The geometry of the window gives each report to the record of the
  /// rows in view (``TranscriptViewportRecord``) with no action of
  /// SwiftUI, and the value of its change is only the rows to mount. Thus
  /// a scroll step that mounts no row, such as a step in which a row leaves
  /// the view, runs no action and evaluates no body. A row that leaves the
  /// view stays mounted until the next body, in the margin of the kept rows
  /// (``TranscriptRowGeometry/keptRowMargin``).
  ///
  /// - Parameter rowsToMount: The positions of the rows that the latest
  ///   report needs and that the window did not mount.
  private func noteRowsToMount(_ rowsToMount: [Int]) {
    #if DEBUG
      BodyEvaluationCounter.note(Self.reportCounterKey(for: session))
    #endif
    guard !rowsToMount.isEmpty else { return }
    mountRequests &+= 1
  }
}

/// The rows in view of the virtual stack of a thread at the last report of
/// its window (``TranscriptRowWindow``), and the direction of their last
/// move.
///
/// The values are not observable: the geometry of the window writes them on
/// each frame of a scroll, off the actions of SwiftUI, and the stack reads
/// them only when the heights change, so that change of the rows in view
/// does not evaluate the stack. The geometry of SwiftUI reads its value off
/// the main actor, so the record holds its values under a lock.
nonisolated final class TranscriptViewportRecord: Sendable {
  /// The values of the record.
  private struct Values {
    /// The rows in view, or `nil` before the first report.
    var value: TranscriptViewport?

    /// Whether the last move of the rows in view went down the
    /// transcript, or `nil` before the first move.
    var movesDown: Bool?
  }

  /// The values, under a lock.
  private let values = Mutex(Values())

  /// The rows in view, or `nil` before the first report.
  var value: TranscriptViewport? {
    values.withLock { $0.value }
  }

  /// Whether the last move of the rows in view went down the transcript,
  /// or `nil` before the first move. The window mounts the lead row of a
  /// live motion in that direction (``TranscriptMountPlan``).
  var movesDown: Bool? {
    values.withLock { $0.movesDown }
  }

  /// Makes a record with no report.
  init() {}

  /// Records a report of the rows in view, and the direction of the move
  /// of the rows in view from the last report.
  ///
  /// - Parameter report: The report, or `nil` when the window is not in a
  ///   scroll view.
  func note(_ report: TranscriptViewport?) {
    values.withLock { values in
      if let old = values.value, let report, let movesDown = report.movesDown(from: old) {
        values.movesDown = movesDown
      }
      values.value = report
    }
  }
}

/// The positions in the transcript of the rows that the virtual stack of a
/// thread mounted at the last body of its window (``TranscriptRowWindow``).
///
/// The value is not observable: the body of the window writes it, and no
/// body reads it to evaluate again.
@MainActor final class TranscriptMountedRows {
  /// The positions, in order.
  var positions: [Int] = []

  /// Makes an empty record.
  init() {}
}
