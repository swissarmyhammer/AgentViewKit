import CoreGraphics
import FoundationModelsACPClient

/// The row keys of the latest changes of a source of row heights, so a
/// reader can read again only the rows that changed since its last read
/// (card 01M8YQETVV54385M9RPD8P88RT).
///
/// The journal keeps at most two times ``limit`` keys. When it has more, it
/// drops the oldest keys, and a reader whose last read is older than the
/// kept keys gets no keys: it must read each row again.
nonisolated struct TranscriptChangeJournal: Equatable, Sendable {
  /// The number of the keys that the journal keeps after it drops the
  /// oldest keys.
  static let limit = 1024

  /// The number of the changes that the journal noted since it was made.
  /// A reader keeps this value as the mark of its read.
  private(set) var end = 0

  /// The number of the changes before the first kept key.
  private var start = 0

  /// The kept keys, the oldest first.
  private var keys: [String] = []

  /// Makes an empty journal.
  init() {}

  /// Notes a change of the row of a row key.
  ///
  /// - Parameter rowKey: The row key.
  mutating func note(_ rowKey: String) {
    keys.append(rowKey)
    end += 1
    guard keys.count > 2 * Self.limit else { return }
    keys.removeFirst(keys.count - Self.limit)
    start = end - Self.limit
  }

  /// The row keys of the changes after a mark.
  ///
  /// - Parameter mark: The ``end`` of the journal at the last read.
  /// - Returns: The row keys, or `nil` when the journal dropped some of
  ///   those changes.
  func rowKeys(since mark: Int) -> ArraySlice<String>? {
    guard mark >= start, mark <= end else { return nil }
    return keys[(mark - start)...]
  }
}

/// The heights of the rows of the virtual stack of a thread from its last
/// geometry, so the stack reads again only the rows whose height can change
/// (``TranscriptRowStack``, card 01M8YQETVV54385M9RPD8P88RT).
///
/// A width animation, such as the animation when the inspector of an app
/// opens, gives the stack a new width on each frame. The height of a row
/// with no layout of its element and no measured size is the published
/// height of the height cache, at each width: the exact height of the cache
/// is that height when the cache has it. Thus a width step reads again only
/// the rows with a layout or a measured size, and the rows that changed. No
/// such far row has an exact height at the new width, so it is not known.
///
/// Each other change reads again the rows whose sources noted a change
/// (``TranscriptChangeJournal``). A change of the rows, of their status
/// lines, of the lengths of the stack or of the height cache reads each
/// row again.
@MainActor final class TranscriptStackRowMemo {
  /// The values of the stack that, when they change, make the memo read
  /// each row again.
  struct Shape: Equatable {
    /// The row keys of the shown rows, in their order.
    let rowKeys: [String]

    /// The status lines of the modelChanged notices.
    let placements: ModelChangePlacements

    /// The lengths of the elements.
    let metrics: TranscriptElementMetrics

    /// The height cache of the thread, or `nil` before the thread has one.
    let cache: ObjectIdentifier?
  }

  /// The values of the rows.
  struct Rows: Equatable {
    /// The height of each row.
    var heights: [CGFloat] = []

    /// Whether each row has the height of its own layout
    /// (``TranscriptElementHeights/isLaidOut(_:width:)``).
    var isLaidOut: [Bool] = []

    /// Whether the height of each row is known
    /// (``TranscriptElementHeights/isKnown(_:width:source:)``).
    var isKnown: [Bool] = []
  }

  /// The values of one row.
  struct Row {
    /// The height of the row.
    let height: CGFloat

    /// Whether the row has the height of its own layout.
    let isLaidOut: Bool

    /// Whether the height of the row is known.
    let isKnown: Bool
  }

  /// The marks of the journals at the last read.
  private struct Marks: Equatable {
    /// The mark of the journal of the layouts of the elements.
    var elements = 0

    /// The mark of the journal of the height cache.
    var cache = 0

    /// The mark of the journal of the measured sizes.
    var measured = 0
  }

  /// The shape of the last read, or `nil` before the first read.
  private var shape: Shape?

  /// The width of the last read.
  private var width: CGFloat = .zero

  /// The width generation of the height cache at the last read.
  private var cacheGeneration: Int?

  /// The marks of the journals at the last read.
  private var marks = Marks()

  /// The values of the rows of the last read.
  private var rows = Rows()

  /// The position of each row key of the last read.
  private var positions: [String: Int] = [:]

  /// Makes an empty memo.
  init() {}

  /// The values of the rows at a width: the values of the last read, and
  /// new values of the rows that can have changed.
  ///
  /// The call reads the journal of the height cache, so a body that calls
  /// it evaluates again when the cache publishes a height.
  ///
  /// - Parameters:
  ///   - shape: The rows and the values that change each row.
  ///   - width: The width of the stack.
  ///   - elements: The layouts of the elements.
  ///   - source: The heights of the static rows of the thread.
  ///   - read: Reads the values of the row at a position of the shape.
  /// - Returns: The values of the rows.
  func rows(
    shape: Shape, width: CGFloat, elements: TranscriptElementHeights, source: TranscriptStaticRowHeights,
    read: (Int) -> Row
  ) -> Rows {
    let cache = source.cache
    let newMarks = Marks(
      elements: elements.changes.end, cache: cache?.changes.end ?? 0, measured: source.measured.changes.end)
    defer {
      self.shape = shape
      self.width = width
      cacheGeneration = cache?.generation
      marks = newMarks
    }
    guard shape == self.shape, var changed = changedRowKeys(elements: elements, source: source) else {
      return readAll(shape, read: read)
    }
    if width != self.width {
      guard let widthChanged = rowKeysOfWidthStep(to: width, elements: elements, source: source) else {
        return readAll(shape, read: read)
      }
      changed.formUnion(widthChanged)
      rows.isKnown = Array(repeating: false, count: rows.isKnown.count)
    }
    for rowKey in changed {
      guard let position = positions[rowKey] else { continue }
      let row = read(position)
      rows.heights[position] = row.height
      rows.isLaidOut[position] = row.isLaidOut
      rows.isKnown[position] = row.isKnown
    }
    return rows
  }

  /// Reads each row of a shape.
  ///
  /// - Parameters:
  ///   - shape: The rows.
  ///   - read: Reads the values of the row at a position.
  /// - Returns: The values of the rows.
  private func readAll(_ shape: Shape, read: (Int) -> Row) -> Rows {
    let read = shape.rowKeys.indices.map(read)
    rows = Rows(heights: read.map(\.height), isLaidOut: read.map(\.isLaidOut), isKnown: read.map(\.isKnown))
    positions = Dictionary(shape.rowKeys.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
    return rows
  }

  /// The row keys whose sources noted a change since the last read.
  ///
  /// - Parameters:
  ///   - elements: The layouts of the elements.
  ///   - source: The heights of the static rows of the thread.
  /// - Returns: The row keys, or `nil` when a journal dropped some of the
  ///   changes.
  private func changedRowKeys(elements: TranscriptElementHeights, source: TranscriptStaticRowHeights) -> Set<String>? {
    guard let fromElements = elements.changes.rowKeys(since: marks.elements),
      let fromMeasured = source.measured.changes.rowKeys(since: marks.measured)
    else { return nil }
    var changed = Set(fromElements).union(fromMeasured)
    if let cache = source.cache {
      guard let fromCache = cache.changes.rowKeys(since: marks.cache) else { return nil }
      changed.formUnion(fromCache)
    }
    return changed
  }

  /// The row keys whose values can change with a step of the width: the
  /// rows with a layout of their element or with a measured size.
  ///
  /// The step keeps the other rows only when no such row can have an exact
  /// height at the new width that the memo did not note: a step of more
  /// than the tolerance of a width, and a height cache that is not at the
  /// new width or that changed its width since the last read. A cache that
  /// changes its width drops each exact height, and its journal notes each
  /// new one.
  ///
  /// - Parameters:
  ///   - width: The new width.
  ///   - elements: The layouts of the elements.
  ///   - source: The heights of the static rows of the thread.
  /// - Returns: The row keys, or `nil` when the memo must read each row
  ///   again.
  private func rowKeysOfWidthStep(
    to width: CGFloat, elements: TranscriptElementHeights, source: TranscriptStaticRowHeights
  ) -> Set<String>? {
    let tolerance = TranscriptMeasuredRowHeights.widthTolerance
    guard abs(width - self.width) > tolerance else { return nil }
    if let cache = source.cache, abs(cache.width - width) <= tolerance, cache.generation == cacheGeneration {
      return nil
    }
    return Set(elements.recordedRowKeys).union(source.measured.rowKeys)
  }
}
