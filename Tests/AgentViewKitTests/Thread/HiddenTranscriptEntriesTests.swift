import AgentViewKitTestSupport
import AppKit
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The hidden entry kinds of a thread (``SwiftUI/View/hiddenTranscriptEntries(_:)``,
/// card ^46v1p3k).
///
/// A hidden entry has no row element, no spacing in the stack of the rows,
/// no tick in the minimap, no search hit and no position in the row index.
/// A change of the hidden set keeps the first shown row in view. The
/// mounted tests put the thread in a borderless window that is never
/// ordered in: no window shows, and no window takes the focus.
@MainActor @Suite(.serialized) struct HiddenTranscriptEntriesTests {
  /// The hidden kinds of the tests.
  static let hidden: Set<TranscriptEntryKind> = [.thought]

  /// The row kinds of one round of the transcript of the stack tests.
  nonisolated static let roundKinds: [TranscriptRowFixtures.Row] = [.agentProse, .thought, .toolCall]

  /// The number of rounds of the stack tests: more rows than the list
  /// shows at one time.
  static let roundCount = 6

  /// The number of answers of the anchor test: many more than the rows in
  /// view.
  static let answerCount = 60

  /// The number of different answer heights, in paragraphs.
  static let paragraphCounts = 4

  /// The distance of the scroll up after the jump of the anchor test, in
  /// points: less than the height of the list. The scroll takes the jump
  /// item out of the scroll position, so the jump does not keep the row in
  /// view by itself.
  static let stepDistance: CGFloat = 150

  /// The largest difference, in points, that the tests count as no
  /// difference. A layout rounds to the pixel.
  static let tolerance: CGFloat = 1

  /// The entries of a session whose transcript is the items.
  ///
  /// - Parameter items: The items of the transcript.
  /// - Returns: The entries of the transcript, in order.
  static func transcript(_ items: [PreviewTranscriptItem]) -> [TranscriptEntry] {
    SessionModel.preview(transcript: items).transcript
  }

  /// ``roundCount`` rounds of the row kinds.
  ///
  /// - Parameter kinds: The row kinds of one round.
  /// - Returns: The items of the transcript.
  static func rounds(of kinds: [TranscriptRowFixtures.Row]) -> [PreviewTranscriptItem] {
    (0..<roundCount).flatMap { _ in kinds.map(\.item) }
  }

  /// The text of the answer at `index`: one to ``paragraphCounts``
  /// paragraphs, so no two neighbor rows have the same height.
  ///
  /// - Parameter index: The index of the answer.
  /// - Returns: The text.
  static func answer(_ index: Int) -> String {
    (0...(index % paragraphCounts)).map { "Hidden answer \(index), paragraph \($0)." }
      .joined(separator: "\n\n")
  }

  /// The height of the content of a list.
  ///
  /// - Parameter thread: The list.
  /// - Returns: The height of the document view of its scroll view.
  static func contentHeight(of thread: MovingThread) throws -> CGFloat {
    try #require(thread.scrollView.documentView).frame.height
  }

  /// Shows the driver of `search` for `session` with the hits of the host
  /// and the hidden kinds, in an `NSHostingView` with no window, and lays
  /// it out one time.
  ///
  /// - Parameters:
  ///   - search: The search of the thread.
  ///   - session: The session that the thread shows.
  ///   - hits: The hits of the host.
  /// - Returns: The host.
  static func hostDriver(
    of search: TranscriptSearch, for session: SessionModel, hits: TranscriptSearchHits
  ) -> NSHostingView<AnyView> {
    let hosting = NSHostingView(
      rootView: AnyView(
        TranscriptSearchDriver(session: session, search: search, store: ExpandedBlocksStore())
          .environment(\.transcriptSearchHits, .constant(hits))
          .hiddenTranscriptEntries(hidden)))
    StyleViewHost.layOut(hosting)
    return hosting
  }

  // MARK: - Kind

  /// A production change that fails this test: the kind of an entry is not
  /// the kind of its case, so the filter hides the wrong rows.
  @Test func eachEntryHasTheKindOfItsCase() {
    let transcript = Self.transcript([.user("Question"), .thought("Thinking"), .agent("Answer")])

    #expect(transcript.map(\.kind) == [.userMessage, .thought, .agentMessage])
  }

  /// A production change that fails this test: the filter drops the
  /// entries of the other kinds, or keeps a hidden entry.
  @Test func aHiddenKindKeepsOnlyTheEntriesOfTheOtherKinds() {
    let transcript = Self.transcript([.user("Question"), .thought("Thinking"), .agent("Answer")])

    #expect(
      transcript.hiding(Self.hidden).map(\.rowKey) == [transcript[0].rowKey, transcript[2].rowKey])
  }

  // MARK: - Row index

  /// A production change that fails this test: the row index reads the
  /// whole transcript, so a hidden entry has a position.
  @Test func theRowIndexGivesNoPositionToAHiddenEntry() {
    let session = SessionModel.preview(transcript: [.user("Question"), .thought("Thinking"), .agent("Answer")])

    let key = session.transcript[1].rowKey

    #expect(TranscriptRowIndex().position(ofRowKey: key, in: session, hiding: Self.hidden) == nil)
  }

  /// A production change that fails this test: the row index counts the
  /// hidden entries, so a row after a hidden entry has the wrong position.
  @Test func theRowIndexCountsOnlyTheShownEntries() {
    let session = SessionModel.preview(transcript: [.user("Question"), .thought("Thinking"), .agent("Answer")])

    let key = session.transcript[2].rowKey

    #expect(TranscriptRowIndex().position(ofRowKey: key, in: session, hiding: Self.hidden) == 1)
  }

  /// A production change that fails this test: the row index keeps the
  /// positions of the last hidden set after a change of the set.
  @Test func theRowIndexFollowsAChangeOfTheHiddenSet() {
    let session = SessionModel.preview(transcript: [.user("Question"), .thought("Thinking"), .agent("Answer")])
    let index = TranscriptRowIndex()
    _ = index.position(ofRowKey: session.transcript[2].rowKey, in: session, hiding: [])

    #expect(index.position(ofRowKey: session.transcript[2].rowKey, in: session, hiding: Self.hidden) == 1)
  }

  // MARK: - Minimap

  /// A production change that fails this test: the minimap reads the whole
  /// transcript, so a hidden entry has a tick.
  @Test func theMinimapShowsNoTickForAHiddenEntry() {
    let transcript = Self.transcript([.user("Question"), .thought("Thinking"), .agent("Answer")])

    #expect(
      ThreadMinimapView.tickEntries(of: transcript, hiding: Self.hidden).map(\.rowKey)
        == [transcript[0].rowKey, transcript[2].rowKey])
  }

  // MARK: - Search

  /// A production change that fails this test: the search reads the whole
  /// transcript, so a hit in a hidden entry is a hit of the thread, and the
  /// positions of the hits count the hidden entries.
  @Test func theSearchFindsNoHitInAHiddenEntry() throws {
    let session = SessionModel.preview(transcript: [.user("Question"), .thought("Thinking"), .agent("Answer")])
    let thoughtID = try #require(TranscriptSearchTests.wireID(of: session.transcript[1]))
    let answerID = try #require(TranscriptSearchTests.wireID(of: session.transcript[2]))
    let search = TranscriptSearch()
    let host = Self.hostDriver(
      of: search, for: session, hits: TranscriptSearchTests.hits([thoughtID, answerID]))

    #expect(search.hits.map(\.position) == [1])
    withExtendedLifetime(host) {}
  }

  // MARK: - Notices

  /// A production change that fails this test: the status line of a notice
  /// after a hidden entry stays at the place of that entry, so it does not
  /// show, or it goes to the start.
  @Test func aNoticeAfterAHiddenEntryIsPlacedAfterTheShownEntryBeforeIt() {
    let session = SessionModel.preview(transcript: [
      .user("u1"), .thought("t1"), ModelChangeNoticeTests.modelChange(after: ModelChangeNoticeTests.secondId),
    ])

    let placements = ModelChangePlacements(
      notices: session.notices, transcript: session.transcript, hiding: Self.hidden)

    #expect(placements.lines(at: .after(session.transcript[0].id)).map(\.title) == [ModelChangeNoticeTests.title])
  }

  /// A production change that fails this test: a thread whose shown
  /// entries are empty shows its empty state, so the status line of a
  /// notice at the start is lost.
  @Test func aThreadWithEachEntryHiddenStillShowsAStatusLineAtTheStart() async throws {
    let session = SessionModel.preview(transcript: [
      .user("u1"), .thought("t1"), ModelChangeNoticeTests.modelChange(after: ModelChangeNoticeTests.secondId),
      .agent("a1"),
    ])
    let everyKind = Set(TranscriptEntryKind.allCases)
    let placements = ModelChangePlacements(
      notices: session.notices, transcript: session.transcript, hiding: everyKind)
    let line = try #require(placements.lines(at: .start).first, "the notice has no place at the start")

    let identifiers = try await ModelChangeNoticeTests.rowIdentifiers(of: session, hidden: everyKind)

    #expect(identifiers == [line.identifier])
  }

  // MARK: - Stack

  /// A production change that fails this test: the stack makes an element
  /// for a hidden entry, so the list reports its row in view.
  @Test func theThreadShowsNoRowOfAHiddenEntry() async throws {
    let session = SessionModel.preview(transcript: [.user("Question"), .thought("Thinking"), .agent("Answer")])
    let shownKeys = Set([session.transcript[0].rowKey, session.transcript[2].rowKey])

    let thread = try await MovingThread.makeCached(session: session, frames: ManualFrames(), hidden: Self.hidden)

    #expect(thread.rowKeysInView == shownKeys)
  }

  /// A production change that fails this test: the stack keeps the height
  /// or the spacing of a hidden entry, so a thread with hidden thoughts is
  /// taller than a thread with no thoughts.
  @Test func aStackWithHiddenThoughtsHasTheHeightOfAStackWithNoThoughts() async throws {
    let withThoughts = try await MovingThread.makeCached(
      session: .preview(transcript: Self.rounds(of: Self.roundKinds)), frames: ManualFrames(), hidden: Self.hidden)
    let withoutThoughts = try await MovingThread.makeCached(
      session: .preview(transcript: Self.rounds(of: Self.roundKinds.filter { $0 != .thought })),
      frames: ManualFrames())

    let height = try Self.contentHeight(of: withThoughts)

    let expected = try Self.contentHeight(of: withoutThoughts)
    #expect(abs(height - expected) <= Self.tolerance, "hidden \(height), none \(expected)")
  }

  /// A production change that fails this test: a change of the hidden set
  /// keeps the old offset, so the scroll view clamps it to the new end, and
  /// the first shown row in view before the change leaves the view. The
  /// list has the height cache of its own store of the expanded blocks.
  @Test func aChangeOfTheHiddenSetKeepsTheFirstShownRowInView() async throws {
    try await Self.expectAChangeOfTheHiddenSetKeepsTheFirstShownRowInView(expandedBlocks: nil)
  }

  /// A production change that fails this test: with the height cache of a
  /// store from the host, as an ``AgentThreadView`` gives, the list reports
  /// the rows of the clamp before its change action, and the action no
  /// longer finds the first shown row that was in view (card ^7zhdtbq).
  @Test func aChangeOfTheHiddenSetWithAHostStoreKeepsTheFirstShownRowInView() async throws {
    try await Self.expectAChangeOfTheHiddenSetKeepsTheFirstShownRowInView(expandedBlocks: ExpandedBlocksStore())
  }

  /// Shows a list of answers and thoughts away from the bottom, hides the
  /// thoughts, and expects the first answer in view before the change to
  /// be the first row in view after it.
  ///
  /// - Parameter expandedBlocks: The store of the expanded blocks that the
  ///   host gives, or `nil` for the store of the list.
  static func expectAChangeOfTheHiddenSetKeepsTheFirstShownRowInView(
    expandedBlocks: ExpandedBlocksStore?
  ) async throws {
    let items = (0..<Self.answerCount).flatMap {
      [PreviewTranscriptItem.agent(Self.answer($0)), .thought("Thought \($0).")]
    }
    let thread = try MovingThread(
      session: .preview(transcript: items), frames: TranscriptDisplayLinkFrames(), expandedBlocks: expandedBlocks)
    thread.settle()
    await thread.jumpAtRest(to: thread.session.transcript[Self.answerCount].rowKey)
    thread.scrollAtRest(to: thread.scrollView.contentView.bounds.origin.y - Self.stepDistance)
    let answerKeys = Set(thread.session.transcript.hiding(Self.hidden).map(\.rowKey))
    let key = try #require(thread.anchors.visibleIDs.first(where: answerKeys.contains), "no answer is in view")

    thread.hiddenEntries.kinds = Self.hidden
    thread.settle()

    #expect(thread.anchors.visibleIDs.first == key, "rows in view: \(thread.anchors.visibleIDs)")
  }
}
