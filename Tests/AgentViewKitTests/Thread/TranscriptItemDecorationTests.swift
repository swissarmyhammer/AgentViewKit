import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The decoration of the rows of a thread (card ^j4dwm2g).
///
/// A host puts a view around the row of each transcript entry with
/// ``SwiftUI/View/transcriptItemDecoration(_:)``, such as a selection
/// ring. The decoration is not an item view override: the rows keep their
/// default look, so the thread keeps its height cache and the still
/// pictures of the moving rows. Each row shows in a window that is never
/// ordered in.
@MainActor @Suite struct TranscriptItemDecorationTests {
  /// The width of the rows, in points.
  static let width: CGFloat = 480

  /// The height of the window of the rows, in points.
  static let windowHeight: CGFloat = 4000

  /// A decoration that puts a probe over the row, which records the item
  /// scope segment that the kit gave to the decoration.
  ///
  /// - Parameter record: The record of the probe.
  /// - Returns: The decoration.
  static func overlay(recordingIn record: DecorationRecord) -> TranscriptItemDecoration {
    { entry, segment, row in
      AnyView(row.overlay { DecorationProbe(record: record, rowKey: entry.rowKey, segment: segment) })
    }
  }

  /// One entry of each row kind.
  static func entryOfEachKind() throws -> [TranscriptEntry] {
    Array(SessionModel.preview(transcript: try TranscriptStaticRowTests.itemOfEachKind()).transcript)
  }

  /// Lays out `rows` in a window that is never ordered in, and closes the
  /// window.
  ///
  /// - Parameter rows: The rows.
  static func layOut(_ rows: some View) {
    let (hosting, window) = UnorderedWindow.mount(
      rows
        .frame(width: width)
        .environment(\.expandedBlocksStore, ExpandedBlocksStore { _ in false })
        .environment(\.codeBlockModelCache, CodeBlockModelCache(limit: CodeBlockModelCache.threadLimit)),
      size: CGSize(width: width, height: windowHeight))
    defer { UnorderedWindow.close(window) }
    StyleViewHost.layOut(hosting)
  }

  // MARK: - The default look

  /// A production change that fails this test: a decoration counts as an
  /// item view override, so a thread with a decoration has no height cache
  /// and no still pictures.
  @Test func aDecorationKeepsTheDefaultLookOfTheRows() {
    var environment = EnvironmentValues()
    environment.transcriptItemDecoration = Self.overlay(recordingIn: DecorationRecord())

    #expect(environment.transcriptRowsHaveDefaultLook)
  }

  // MARK: - The live row

  /// A production change that fails this test: the row of a kind does not
  /// show the decoration, or the kit gives the decoration a segment that
  /// is not the item scope of the row.
  @Test func theRowOfEachKindShowsTheDecorationWithItsItemScope() throws {
    let entries = try Self.entryOfEachKind()
    let record = DecorationRecord()

    Self.layOut(
      VStack(alignment: .leading) {
        ForEach(entries) { entry in ItemRow(entry: entry) }
      }
      .transcriptItemDecoration { entry, segment, row in
        row.overlay { DecorationProbe(record: record, rowKey: entry.rowKey, segment: segment) }
      })

    #expect(record.segments == Dictionary(uniqueKeysWithValues: entries.map { ($0.rowKey, $0.itemScopeSegment) }))
  }

  /// A production change that fails this test: a decoration replaces the
  /// item view override of a case, so the override does not show.
  @Test func anItemViewOverrideShowsInsideADecoration() throws {
    let entry = try #require(try Self.entryOfEachKind().first { if case .plan = $0 { true } else { false } })
    let override = SlotProbeRecord()

    Self.layOut(
      ItemRow(entry: entry)
        .planView { _ in SlotProbe(record: override) }
        .environment(\.transcriptItemDecoration, Self.overlay(recordingIn: DecorationRecord())))

    #expect(override.isShown)
  }

  // MARK: - The still picture of a moving row

  /// A production change that fails this test: the flat form of a moving
  /// row does not show the decoration, so a selection ring goes away
  /// while the rows move.
  @Test(arguments: TranscriptFlatRowTests.flatRows)
  func theFlatFormOfAMovingRowShowsTheDecorationWithItsItemScope(row: TranscriptRowFixtures.Row) async {
    let host = await StaticRowHost.makeCached(row, width: Self.width)
    let record = DecorationRecord()
    host.itemDecoration = Self.overlay(recordingIn: record)

    host.enterWhileMoving()

    #expect(record.segments == [host.entry.rowKey: host.entry.itemScopeSegment])
  }

  /// A production change that fails this test: a decoration makes a
  /// moving row build the views of its real row, in place of its flat form.
  @Test(arguments: TranscriptFlatRowTests.flatRows)
  func aDecoratedRowThatEntersWhileMovingBuildsNoViewOfTheRealRow(row: TranscriptRowFixtures.Row) async {
    let host = await StaticRowHost.makeCached(row, width: Self.width)
    host.itemDecoration = Self.overlay(recordingIn: DecorationRecord())

    #expect(TranscriptFlatRowTests.realViewBodies(whenEntering: host) == 0)
  }

  // MARK: - The height of a decorated row

  /// A production change that fails this test: the kit puts the decoration
  /// in a frame, a padding or a stack that changes the size of the row, so
  /// the height of the cache is not the height of the decorated row.
  @Test(arguments: TranscriptFlatRowTests.flatRows)
  func theCachedHeightIsTheHeightOfARowWithAnOverlayDecoration(row: TranscriptRowFixtures.Row) async throws {
    let entry = try TranscriptRowHeightBed.entry([row.item])

    try await TranscriptRowHeightBed.expectCachedHeightMatchesTheMountedRow(
      entry, width: TranscriptRowHeightBed.regularWidth, expanded: row.isExpanded,
      measure: EditorLayoutTranscriptTextMeasure(), decoration: Self.overlay(recordingIn: DecorationRecord()))
  }
}

/// The record of the ``DecorationProbe`` views of the rows: the item scope
/// segment that the kit gave to the decoration of each row, by row key.
@MainActor final class DecorationRecord {
  /// The segment of each row that showed the probe, by row key.
  private(set) var segments: [String: FocusSegment] = [:]

  /// Records that the row of `rowKey` showed the probe with `segment`.
  ///
  /// - Parameters:
  ///   - segment: The item scope segment that the decoration got.
  ///   - rowKey: The row key of the entry of the row.
  func note(_ segment: FocusSegment, of rowKey: String) {
    segments[rowKey] = segment
  }
}

/// A view that a test decoration puts over a row, and that records the
/// item scope segment of the row when the row shows it.
///
/// The probe records in `onChange(of:initial:)`, not in its body, so a
/// layout pass records it one time.
struct DecorationProbe: View {
  /// The record that gets the segment.
  let record: DecorationRecord

  /// The row key of the entry of the row.
  let rowKey: String

  /// The item scope segment that the decoration got.
  let segment: FocusSegment

  var body: some View {
    Color.clear
      .onChange(of: segment, initial: true) {
        record.note(segment, of: rowKey)
      }
  }
}
