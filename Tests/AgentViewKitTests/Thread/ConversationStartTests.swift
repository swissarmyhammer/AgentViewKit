#if DEBUG
  import AppKit
  import EditorTestSupport
  import FoundationModelsACPClient
  import SwiftUI
  import Testing

  @testable import AgentViewKit

  /// The start of a long thread: its first layouts and its first scroll to
  /// the bottom (card ^mbzdaw3).
  ///
  /// The list starts at the bottom. In each start condition of
  /// ``ConversationStartTests/Start``, the list ends at the bottom, and no
  /// row becomes real at a start position that the user never sees: each
  /// answer that made its EditorKit model in the start is a row in view at
  /// the bottom. In a release flick trace, a start that showed the top of
  /// the list for one pass made about 18 more editors in the flick.
  ///
  /// The list is a ``MovingThread`` in a borderless window that is never
  /// ordered in. The test waits only for events: the first scroll to the
  /// bottom that the manager sends (``BottomScrollRecord``), and the
  /// computation of the height cache.
  @MainActor @Suite(.serialized) struct ConversationStartTests {
    /// When the exact heights of the height cache come, in a start.
    nonisolated enum Heights: String, CaseIterable, Sendable {
      /// The list has no height cache.
      case none

      /// The cache publishes the heights before the layout of the first
      /// scroll to the bottom.
      case beforeFirstScroll

      /// The cache publishes the heights after the layout of the first
      /// scroll to the bottom.
      case afterFirstScroll
    }

    /// One start condition of a thread.
    nonisolated struct Start: CustomTestStringConvertible, Sendable {
      /// The number of answers of the transcript.
      let count: Int

      /// When the exact heights come.
      let heights: Heights

      /// Whether the host lays the list out before it is in a window
      /// (``MovingThread``).
      let laysOutBeforeWindow: Bool

      /// The height of each clear bar over the list, or zero for no bars.
      let barHeight: CGFloat

      /// The name of the answer texts of the condition, so the models of
      /// one condition do not count for another.
      var name: String {
        "start-\(count)-\(heights.rawValue)-\(laysOutBeforeWindow ? "early" : "window")-bars\(Int(barHeight))"
      }

      /// The name of the condition in the test report.
      var testDescription: String { name }
    }

    /// The numbers of answers: a transcript of one page, and a transcript
    /// longer than one page (``ConversationLayout/defaultPageSize``).
    nonisolated static let counts = [120, 312]

    /// The height of a bar of the conditions with bars: the height of the
    /// bars of ``TranscriptBarBandTests``, a quarter of the list.
    nonisolated static let barHeight: CGFloat = 150

    /// The heights of the bars: no bars, and bars of ``barHeight``.
    nonisolated static let barHeights: [CGFloat] = [.zero, barHeight]

    /// Each start condition.
    nonisolated static let starts: [Start] = counts.flatMap { count in
      Heights.allCases.flatMap { heights in
        [true, false].flatMap { early in
          barHeights.map { Start(count: count, heights: heights, laysOutBeforeWindow: early, barHeight: $0) }
        }
      }
    }

    /// The number of different answer heights, in paragraphs.
    static let paragraphCounts = 5

    /// The largest distance, in points, that the test counts as no
    /// distance. A layout rounds to the pixel.
    static let tolerance: CGFloat = 1

    /// The text of an answer: one to ``paragraphCounts`` paragraphs, so no
    /// two neighbor rows have the same height.
    ///
    /// - Parameters:
    ///   - index: The index of the answer.
    ///   - name: The name of the condition.
    /// - Returns: The text.
    static func answer(_ index: Int, in name: String) -> String {
      (0...(index % paragraphCounts)).map { "\(name) answer \(index), paragraph \($0)." }
        .joined(separator: "\n\n")
    }

    /// Shows the list of a condition, and runs its start: the first layouts,
    /// the first scroll to the bottom and, with a cache, the exact heights
    /// at the time of the condition.
    ///
    /// - Parameter start: The condition.
    /// - Returns: The list after the start, at rest.
    static func run(_ start: Start) async throws -> MovingThread {
      BodyEvaluationCounter.reset(prefix: RenderedMarkdownView.modelCounterKeyPrefix + start.name)
      let session = SessionModel.preview(transcript: (0..<start.count).map { .agent(answer($0, in: start.name)) })
      let thread = try MovingThread(
        session: session, frames: ManualFrames(),
        expandedBlocks: start.heights == .none ? nil : ExpandedBlocksStore(), barHeight: start.barHeight,
        laysOutBeforeWindow: start.laysOutBeforeWindow)
      await ObservationWait.until { thread.bottomScrolls.count > 0 }
      if start.heights == .beforeFirstScroll {
        try await computeHeights(of: thread)
      }
      thread.settle()
      if start.heights == .afterFirstScroll {
        try await computeHeights(of: thread)
      }
      thread.settle()
      return thread
    }

    /// Computes the exact height of each row in the cache of the list.
    ///
    /// - Parameter thread: The list.
    static func computeHeights(of thread: MovingThread) async throws {
      let cache = try #require(thread.heights.cache, "the list has no height cache")
      await cache.computeHeights(of: thread.session.transcript.map(\.rowKey))
    }

    /// The positions of the answers that made an EditorKit model.
    ///
    /// - Parameters:
    ///   - thread: The list.
    ///   - start: The condition.
    /// - Returns: The positions, in order.
    static func realPositions(of thread: MovingThread, start: Start) -> [Int] {
      (0..<start.count).filter {
        BodyEvaluationCounter.count(RenderedMarkdownView.modelCounterKey(for: answer($0, in: start.name))) > 0
      }
    }

    /// The positions of the answers whose text is in view: in the part
    /// between the bars, or under a bar, whose glass shows the rows under it.
    ///
    /// - Parameters:
    ///   - thread: The list.
    ///   - start: The condition.
    /// - Returns: The positions, in order.
    static func positionsInView(of thread: MovingThread, start: Start) -> [Int] {
      let bounds = thread.hosting.convert(thread.hosting.bounds, to: nil)
      let texts = Set(
        thread.textViews.filter { $0.convert($0.bounds, to: nil).intersects(bounds) }.map(\.string))
      return (0..<start.count).filter { texts.contains(answer($0, in: start.name)) }
    }

    /// A production change that fails this test: a layout of the start
    /// reads the offset of a scroll view that is not at the bottom yet, and
    /// the list then unpins, or the first scroll to the bottom stops away
    /// from the bottom.
    @Test(arguments: starts)
    func theListIsAtTheBottomAfterTheStart(_ start: Start) async throws {
      let thread = try await Self.run(start)
      let end = thread.scrollView.contentView.bounds.maxY - thread.scrollView.contentInsets.bottom
      let documentHeight = try #require(thread.scrollView.documentView).frame.height

      #expect(abs(documentHeight - end) <= Self.tolerance, "the list ends at \(end) of \(documentHeight)")
    }

    /// A production change that fails this test: a layout of the start
    /// reports the rows at the top of the list, or rows of estimated
    /// heights, and the window of the stack mounts them, so their editors
    /// are made for a place that the user never sees.
    @Test(arguments: starts)
    func onlyTheRowsInViewAtTheBottomBecomeRealInTheStart(_ start: Start) async throws {
      let thread = try await Self.run(start)
      let inView = Self.positionsInView(of: thread, start: start)

      let real = Self.realPositions(of: thread, start: start)

      #expect(Set(real).isSubset(of: inView), "real rows \(real), rows in view \(inView)")
    }
  }
#endif
