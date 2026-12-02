#if DEBUG
  import AgentViewKitTestSupport
  import AppKit
  import EditorTestSupport
  import FoundationModelsACPClient
  import SwiftUI
  import Testing

  @testable import AgentViewKit

  /// The first scroll to the bottom of a thread whose bottom bar is taller
  /// than the list for a short time (card ^6cqgyfz).
  ///
  /// In the inspector screen of the review gallery, the bottom bar of the
  /// thread got a transient height of 1135.5 pt, taller than the list. While
  /// a bar is that tall, the scroll view of the list has no part in view: the
  /// height of its container is zero. When the bar gets its real height, the
  /// container grows, and the scroll view moves the list to the top of its
  /// content, also with the bottom anchor for size changes. The list then
  /// stopped away from the bottom and showed the pill, unless a later layout
  /// pass applied the row of the first scroll again.
  ///
  /// The list is in a borderless window that is never ordered in. The test
  /// waits only for events: the first scroll to the bottom that the manager
  /// sends (``BottomScrollRecord``), and then the scroll back to the bottom
  /// after the change of the bar, or the unpin of the manager. It lays the
  /// host out synchronously.
  @MainActor @Suite(.serialized) struct ConversationTallBarTests {
    /// When the bottom bar gets its real height.
    nonisolated enum Moment: String, CaseIterable, Sendable {
      /// In the first scroll to the bottom that the manager sends: after
      /// the list wrote the scroll position, before the layout that applies
      /// it.
      case whenTheScrollIsSent

      /// After the layout that applies the first scroll to the bottom.
      case afterTheLayoutOfTheScroll
    }

    /// The transient height of the bottom bar of the inspector screen, in
    /// points: taller than the list (``AnswerTextHitTests/size``).
    static let tallBarHeight: CGFloat = 1135.5

    /// The real height of the bottom bar, in points.
    static let barHeight: CGFloat = 150

    /// The height of the top bar, in points: the header of a thread.
    static let topBarHeight: CGFloat = 47

    /// The number of answers: together they are taller than the part of
    /// the list between the bars.
    static let answerCount = 8

    /// The number of different answer heights, in paragraphs.
    static let paragraphCounts = 4

    /// The largest distance, in points, that the test counts as no
    /// distance. A layout rounds to the pixel.
    static let tolerance: CGFloat = 1

    /// The height of the bottom bar, which the test changes.
    @MainActor @Observable final class BarHeight {
      /// The height, in points.
      var value = ConversationTallBarTests.tallBarHeight
    }

    /// A clear bar with the height of a ``BarHeight``. The body reads the
    /// height, so a change lays the bar out again.
    struct Bar: View {
      /// The height of the bar.
      let height: BarHeight

      var body: some View {
        Color.clear.frame(height: height.value)
      }
    }

    /// The text of an answer: one to ``paragraphCounts`` paragraphs.
    ///
    /// - Parameter index: The index of the answer.
    /// - Returns: The text.
    static func answer(_ index: Int) -> String {
      (0...(index % paragraphCounts)).map { "Answer \(index), paragraph \($0), with some words." }
        .joined(separator: "\n\n")
    }

    /// Shows a list whose bottom bar is taller than the list, gives the bar
    /// its real height at `moment`, and lays the list out to rest.
    ///
    /// - Parameter moment: When the bar gets its real height.
    /// - Returns: The scroll view of the list and the manager of the list.
    static func run(_ moment: Moment) async throws -> (scrollView: NSScrollView, anchors: ScrollAnchorManager) {
      let session = SessionModel.preview(transcript: (0..<answerCount).map { .agent(answer($0)) })
      let anchors = ScrollAnchorManager()
      let bar = BarHeight()
      let list = ConversationView(session: session, anchors: anchors, frames: ManualFrames())
        .safeAreaBar(edge: .top) { Color.clear.frame(height: topBarHeight) }
        .safeAreaBar(edge: .bottom) { Bar(height: bar) }
      let window = AnswerTextHitTests.mount(list)
      let hosting = try #require(window.contentView)
      let scrollView = try #require(
        views(ofType: NSScrollView.self, in: hosting).max { $0.frame.height < $1.frame.height })
      let send = anchors.onScroll
      anchors.onScroll = { target in
        send(target)
        if moment == .whenTheScrollIsSent {
          bar.value = barHeight
        }
      }
      let scrolls = BottomScrollRecord()
      scrolls.observe(anchors)
      await ObservationWait.until { scrolls.count > 0 }
      hosting.layoutSubtreeIfNeeded()
      bar.value = barHeight
      hosting.layoutSubtreeIfNeeded()
      // The list sends its scroll back to the bottom on a main-actor turn
      // after the layout of the change. Without it, the list unpins in that
      // layout, so the wait ends at once.
      await ObservationWait.until { scrolls.count > 1 || !anchors.isPinnedToBottom }
      hosting.layoutSubtreeIfNeeded()
      PendingRunLoopBlocks.run()
      hosting.layoutSubtreeIfNeeded()
      return (scrollView, anchors)
    }

    /// A production change that fails this test: the list takes a scroll
    /// geometry with no part in view as a geometry at the bottom, or it
    /// does not go back to the bottom when the part in view comes back.
    @Test(arguments: Moment.allCases)
    func theListEndsAtTheBottomAfterTheBarGetsItsHeight(_ moment: Moment) async throws {
      let (scrollView, _) = try await Self.run(moment)
      let end = scrollView.contentView.bounds.maxY - scrollView.contentInsets.bottom
      let documentHeight = try #require(scrollView.documentView).frame.height

      #expect(abs(documentHeight - end) <= Self.tolerance, "the list ends at \(end) of \(documentHeight)")
    }

    /// A production change that fails this test: a geometry with no part in
    /// view, or the move to the top of the content when the part in view
    /// comes back, unpins the manager, so the pill shows.
    @Test(arguments: Moment.allCases)
    func theListStaysPinnedAfterTheBarGetsItsHeight(_ moment: Moment) async throws {
      let (_, anchors) = try await Self.run(moment)

      #expect(anchors.isPinnedToBottom)
    }
  }
#endif
