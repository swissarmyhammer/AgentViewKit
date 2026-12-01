import AppKit
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The store of the expanded blocks that a ``ConversationView`` makes when
/// the host gives no store (card ^3gqqhkw, ^tkd007j).
///
/// The height cache of the rows needs a store
/// (``TranscriptStaticRowHeights/makeCache(theme:expandedBlocks:hasDefaultLook:messageFooter:imageFolder:toolCallOutputHidden:pictureByteLimit:)``).
/// A bare `ConversationView(session:)` must thus have a store of its own,
/// so its rows have their cached heights and show still pictures while
/// they move. A store from the host still wins. The rows, the cache and an
/// agent command scope around the list read the same store.
///
/// Each test shows a ``MovingThread`` in a window that is never ordered
/// in. No window shows, and no window takes the focus.
@MainActor @Suite struct ConversationDefaultExpandedBlocksTests {
  /// The largest difference between the cached and the measured height of
  /// a row (``TranscriptRowHeightBed/tolerance``).
  static let tolerance = TranscriptRowHeightBed.tolerance

  /// The number of answers of the motion test: more than the rows in view.
  static let farJumpAnswerCount = 60

  /// The distance of the jump of the motion test, in points: more than the
  /// list makes around the rows in view at the bottom, so the rows in view
  /// after the jump were never shown.
  static let farJumpDistance: CGFloat = 4_000

  /// A short transcript that fits in the list: each row is real at rest
  /// from the start, so the list measures each row. The last row is a tool
  /// call with an output, which is taller when it is expanded.
  static func shortSession() -> SessionModel {
    .preview(transcript: [
      TranscriptRowFixtures.userMessage, TranscriptRowFixtures.agentProse, TranscriptRowFixtures.commandOutput,
    ])
  }

  /// The rows of `thread` whose cached height is not the measured height
  /// of the real row, each with its two heights.
  ///
  /// - Parameter thread: The list at rest, with a cache.
  /// - Returns: A line for each row with a difference, or for each row
  ///   with no cached or no measured height.
  static func heightMismatches(in thread: MovingThread) throws -> [String] {
    let cache = try #require(thread.heights.cache, "the list has no height cache")
    return thread.session.transcript.compactMap { entry in
      let cached = cache.height(of: entry.id, width: cache.width)
      let measured = thread.heights.measured.height(of: entry.id, width: cache.width)
      guard let cached, let measured, abs(cached - measured) <= tolerance else {
        return "\(entry.rowKey): cached \(String(describing: cached)), measured \(String(describing: measured))"
      }
      return nil
    }
  }

  /// The cached height of the last row of `thread`.
  ///
  /// - Parameter thread: The list, with a cache.
  /// - Returns: The height.
  static func lastRowCachedHeight(of thread: MovingThread) throws -> CGFloat {
    let cache = try #require(thread.heights.cache, "the list has no height cache")
    let last = try #require(thread.session.transcript.last)
    return try #require(cache.height(of: last.id, width: cache.width))
  }

  /// A production change that fails this test: a ``ConversationView``
  /// with no store from the host makes no store, so its rows have no
  /// height cache, or the cache reads another store than the rows, so a
  /// cached height is not the height of the real row.
  @Test func aListWithNoHostStoreCachesTheMeasuredHeightOfEachRow() async throws {
    let thread = try await MovingThread.makeCached(
      session: Self.shortSession(), frames: ManualFrames(), expandedBlocks: nil)

    #expect(try Self.heightMismatches(in: thread).isEmpty)
  }

  /// A production change that fails this test: a ``ConversationView``
  /// with no store from the host has no height cache, so a row that comes
  /// into the list in a live motion, and was never real, mounts its
  /// editors and is not a still picture.
  @Test func aListWithNoHostStoreShowsStillPicturesOfTheRowsThatMove() async throws {
    let answers = AnswerText.transcript(count: Self.farJumpAnswerCount, in: "defaultStoreJump", withCodeFence: true)
    let thread = try await MovingThread.makeCached(
      session: .preview(transcript: answers), frames: ManualFrames(), expandedBlocks: nil)
    let atRest = thread.rowKeysInView

    thread.startMoving()
    thread.step(by: Self.farJumpDistance, isLive: true)
    thread.settle()

    try #require(
      !thread.rowKeysInView.isEmpty && thread.rowKeysInView.isDisjoint(with: atRest),
      "rows in view \(thread.rowKeysInView.sorted()) at rest \(atRest.sorted())")
    #expect(thread.textViewsInView.isEmpty, "\(thread.textViewsInView.count) editors in view")
  }

  /// A production change that fails this test: the list puts its own
  /// store into the environment of its rows also when the host gives a
  /// store, so the expanded state of the host has no effect on the rows
  /// and on the cache.
  @Test func aHostStoreSetsTheCachedHeightOfARow() async throws {
    let collapsed = try await MovingThread.makeCached(
      session: Self.shortSession(), frames: ManualFrames(), expandedBlocks: ExpandedBlocksStore { _ in false })
    let expanded = try await MovingThread.makeCached(
      session: Self.shortSession(), frames: ManualFrames(), expandedBlocks: ExpandedBlocksStore { _ in true })

    #expect(try Self.lastRowCachedHeight(of: expanded) > Self.lastRowCachedHeight(of: collapsed))
  }

  /// A production change that fails this test: an agent command scope
  /// around a list with no host store gets no store, so Expand All is not
  /// available, or the scope, the rows and the cache read different
  /// stores, so the cached height does not follow the expanded real row.
  @Test func expandAllOfAScopeAroundTheListChangesTheCachedHeightAsTheRowChanges() async throws {
    let thread = try await MovingThread.makeCached(
      session: Self.shortSession(), frames: ManualFrames(), expandedBlocks: nil, isInCommandScope: true)
    let target = try #require(thread.commandTargets.target, "the scope gave no target")
    let cache = try #require(thread.heights.cache, "the list has no height cache")
    let last = try #require(thread.session.transcript.last)
    let before = try #require(cache.height(of: last.rowKey))

    try #require(target.perform(.toggleExpandAll), "Expand All is not available")
    await cache.finishPendingHeights()
    thread.settle()

    try #require(cache.height(of: last.rowKey) != before, "the cached height of the last row did not change")

    #expect(try Self.heightMismatches(in: thread).isEmpty)
  }

  /// A production change that fails this test: the list uses one store
  /// for each session that it shows, so a new session of the list reads
  /// the expanded state of the session before it.
  @Test func eachSessionHasItsOwnDefaultStore() {
    let stores = PerSessionStore { ExpandedBlocksStore() }

    #expect(stores.value(for: SessionId(rawValue: "first")) !== stores.value(for: SessionId(rawValue: "second")))
  }

  /// A production change that fails this test: the list makes a new store
  /// on each read, so a return to a session loses its expanded state.
  @Test func aSessionKeepsItsDefaultStore() {
    let stores = PerSessionStore { ExpandedBlocksStore() }
    let id = SessionId(rawValue: "kept")

    #expect(stores.value(for: id) === stores.value(for: id))
  }
}
