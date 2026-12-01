import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The light decoration of the still pictures of moving rows (card
/// ^gf3m4df).
///
/// With ``SwiftUI/View/transcriptItemDecoration(_:moving:)``, the flat form
/// of a row shows the `moving` decoration while the rows move. A real row
/// and a flat row that waits at rest show the full decoration. Each row
/// shows in a window that is never ordered in.
@MainActor @Suite struct TranscriptMovingItemDecorationTests {
  /// The width of the rows, in points.
  static let width: CGFloat = 480

  /// The kind of the probe of the full decoration.
  static let restKind = "rest"

  /// The kind of the probe of the moving decoration.
  static let movingKind = "moving"

  /// The kind of the probe of the one-closure decoration.
  static let oneKind = "one"

  /// Puts the two decorations of the overload on a view: each puts a probe
  /// of its kind over the row.
  ///
  /// - Parameters:
  ///   - view: The view that gets the decorations.
  ///   - record: The record of the probes.
  /// - Returns: The decorated view.
  static func decorateWithTwoClosures(_ view: AnyView, recordingIn record: DecorationKindRecord) -> AnyView {
    AnyView(
      view.transcriptItemDecoration { entry, _, row in
        row.overlay { DecorationKindProbe(record: record, rowKey: entry.rowKey, kind: restKind) }
      } moving: { entry, _, row in
        row.overlay { DecorationKindProbe(record: record, rowKey: entry.rowKey, kind: movingKind) }
      })
  }

  /// Puts the one-closure decoration on a view: it puts a probe of
  /// ``oneKind`` over the row.
  ///
  /// - Parameters:
  ///   - view: The view that gets the decoration.
  ///   - record: The record of the probes.
  /// - Returns: The decorated view.
  static func decorateWithOneClosure(_ view: AnyView, recordingIn record: DecorationKindRecord) -> AnyView {
    AnyView(
      view.transcriptItemDecoration { entry, _, row in
        row.overlay { DecorationKindProbe(record: record, rowKey: entry.rowKey, kind: oneKind) }
      })
  }

  // MARK: - The two closures

  /// A production change that fails this test: the flat form of a moving
  /// row shows the full decoration, or both decorations.
  @Test(arguments: TranscriptFlatRowTests.flatRows)
  func theFlatFormOfAMovingRowShowsOnlyTheMovingDecoration(row: TranscriptRowFixtures.Row) async {
    let host = await StaticRowHost.makeCached(row, width: Self.width)
    let record = DecorationKindRecord()
    host.hostModifiers = { Self.decorateWithTwoClosures($0, recordingIn: record) }

    host.enterWhileMoving()

    #expect(record.kinds == [host.entry.rowKey: [Self.movingKind]])
  }

  /// A production change that fails this test: the flat form of a row that
  /// waits at rest shows the moving decoration, so the row at rest loses
  /// its commands.
  @Test(arguments: TranscriptFlatRowTests.flatRows)
  func theFlatFormOfAWaitingRowShowsOnlyTheFullDecoration(row: TranscriptRowFixtures.Row) async throws {
    let host = await StaticRowHost.makeCached(row, width: Self.width, frames: ManualFrames())
    host.hostModifiers = { Self.decorateWithTwoClosures($0, recordingIn: DecorationKindRecord()) }
    host.enterWhileMoving()
    PendingRunLoopBlocks.run()
    let record = DecorationKindRecord()
    host.hostModifiers = { Self.decorateWithTwoClosures($0, recordingIn: record) }

    host.show(rowsMove: false)
    try #require(host.textViewCount == 0)

    #expect(record.kinds == [host.entry.rowKey: [Self.restKind]])
  }

  /// A production change that fails this test: a real row shows the moving
  /// decoration, or both decorations.
  @Test func theRealRowOfEachKindShowsOnlyTheFullDecoration() throws {
    let entries = try TranscriptItemDecorationTests.entryOfEachKind()
    let record = DecorationKindRecord()

    TranscriptItemDecorationTests.layOut(
      Self.decorateWithTwoClosures(
        AnyView(
          VStack(alignment: .leading) {
            ForEach(entries) { entry in ItemRow(entry: entry) }
          }), recordingIn: record))

    #expect(record.kinds == Dictionary(uniqueKeysWithValues: entries.map { ($0.rowKey, [Self.restKind]) }))
  }

  // MARK: - The one closure

  /// A production change that fails this test: the one-closure form does
  /// not decorate the flat form of a moving row.
  @Test(arguments: TranscriptFlatRowTests.flatRows)
  func theOneClosureFormDecoratesTheFlatFormOfAMovingRow(row: TranscriptRowFixtures.Row) async {
    let host = await StaticRowHost.makeCached(row, width: Self.width)
    let record = DecorationKindRecord()
    host.hostModifiers = { Self.decorateWithOneClosure($0, recordingIn: record) }

    host.enterWhileMoving()

    #expect(record.kinds == [host.entry.rowKey: [Self.oneKind]])
  }

  /// A production change that fails this test: an inner one-closure
  /// decoration keeps the moving decoration of an outer two-closure
  /// decoration, so the inner modifier does not replace the outer one.
  @Test func anInnerOneClosureDecorationReplacesTheMovingDecorationOfAnOuterOne() async {
    let host = await StaticRowHost.makeCached(.agentProse, width: Self.width)
    let record = DecorationKindRecord()
    host.hostModifiers = {
      Self.decorateWithTwoClosures(Self.decorateWithOneClosure($0, recordingIn: record), recordingIn: record)
    }

    host.enterWhileMoving()

    #expect(record.kinds == [host.entry.rowKey: [Self.oneKind]])
  }
}

/// The record of the ``DecorationKindProbe`` views of the rows: the kinds
/// of the probes that each row showed, by row key.
@MainActor final class DecorationKindRecord {
  /// The kinds of the probes of each row, by row key.
  private(set) var kinds: [String: Set<String>] = [:]

  /// Records that the row of `rowKey` showed a probe of `kind`.
  ///
  /// - Parameters:
  ///   - kind: The kind of the probe.
  ///   - rowKey: The row key of the entry of the row.
  func note(_ kind: String, of rowKey: String) {
    kinds[rowKey, default: []].insert(kind)
  }
}

/// A view that a test decoration puts over a row, and that records its kind
/// when the row shows it.
///
/// The probe records when it shows, and when its record or its kind
/// changes, so a probe that stays in place records in a new record too.
struct DecorationKindProbe: View {
  /// The record that gets the kind.
  let record: DecorationKindRecord

  /// The row key of the entry of the row.
  let rowKey: String

  /// The kind of the probe.
  let kind: String

  var body: some View {
    Color.clear
      .onChange(of: Mark(record: ObjectIdentifier(record), kind: kind), initial: true) {
        record.note(kind, of: rowKey)
      }
  }

  /// The values that make the probe record again when they change.
  struct Mark: Equatable {
    /// The identity of the record.
    let record: ObjectIdentifier

    /// The kind of the probe.
    let kind: String
  }
}
