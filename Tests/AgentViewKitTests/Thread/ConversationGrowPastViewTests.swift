import AgentViewKitTestSupport
import AppKit
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// A thread that follows the bottom keeps its bottom in view when one
/// answer grows from shorter than the view to taller than the view (card
/// ^92mm5yt).
///
/// While the content of the list is shorter than the part in view, SwiftUI
/// puts the content at the bottom with a tall top inset. When the content
/// grows past the part in view, SwiftUI makes the top inset the height of
/// the top bar again, and AppKit then moves the clip view to the top of the
/// content. In the same update, the bottom anchor for size changes usually
/// moves the list to the new bottom. In the Testudo CI run 46575265729 and
/// in its scroll trace, that anchor did not apply in that update: the clip
/// view stopped at the top of the content (y = -99). The scroll to the
/// bottom of the append had already gone to the short content, so nothing
/// moved the list to the bottom again, and the chat showed the top of the
/// long answer.
///
/// The bed reproduces that update with no window: an observer of the clip
/// view lets the move to the top of the content happen, and puts back the
/// one move of the bottom anchor after it. The list is in a borderless
/// window that is never ordered in. Each step is a synchronous layout pass,
/// one run of the main-actor tasks that are scheduled now, or one pass of
/// the main run loop that does not wait.
@MainActor @Suite(.serialized) struct ConversationGrowPastViewTests {
  /// The size of the list: the size of the chat of the Testudo window in
  /// the trace.
  static let size = CGSize(width: 580, height: 800)

  /// The height of the bar over the top of the list: the top inset of the
  /// chat in the trace.
  static let topBarHeight: CGFloat = 99

  /// The height of the bar over the bottom of the list.
  static let bottomBarHeight: CGFloat = 110

  /// The number of paragraphs that the answer gets in its second chunk:
  /// together they are taller than the part of the list in view.
  static let paragraphCount = 40

  /// The message id of the answer.
  static let answerID = "grow-past-view-answer"

  /// The number of layout passes after the growth.
  static let passCount = 4

  /// The largest distance, in points, that the test counts as no distance.
  static let tolerance: CGFloat = 1

  /// The text of the second chunk of the answer.
  static var longText: String {
    (0..<paragraphCount).map { "\n\nParagraph \($0) of the long answer." }.joined()
  }

  /// The distance from the bottom of the part of the list in view to the
  /// end of the content, in points.
  ///
  /// - Parameter scrollView: The scroll view of the list.
  /// - Returns: The distance. Zero is the bottom.
  static func distanceFromEnd(of scrollView: NSScrollView) -> CGFloat {
    let end = scrollView.contentView.bounds.maxY - scrollView.contentInsets.bottom
    return (scrollView.documentView?.frame.height ?? 0) - end
  }

  /// Shows the list of `session` with its bars in a borderless window that
  /// is never ordered in, and lays it out one time.
  ///
  /// - Parameters:
  ///   - session: The session of the list.
  ///   - anchors: The manager of the scroll position of the list.
  /// - Returns: The window. Its content view is the host of the list.
  static func mount(_ session: SessionModel, anchors: ScrollAnchorManager) -> NSWindow {
    let list = ConversationView(session: session, anchors: anchors, frames: ManualFrames())
      .safeAreaBar(edge: .top) { Color.clear.frame(height: topBarHeight) }
      .safeAreaBar(edge: .bottom) { Color.clear.frame(height: bottomBarHeight) }
      .frame(width: size.width, height: size.height)
    let hosting = NSHostingView(rootView: list)
    let window = NSWindow(
      contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: true)
    window.isReleasedWhenClosed = false
    window.contentView = hosting
    hosting.layoutSubtreeIfNeeded()
    return window
  }

  /// Lays `hosting` out, runs one pass of the main run loop that does not
  /// wait, and runs the main-actor tasks that are scheduled now, such as
  /// the scroll of the manager.
  ///
  /// - Parameter hosting: The host of the list.
  static func step(_ hosting: NSView) async {
    hosting.layoutSubtreeIfNeeded()
    PendingRunLoopBlocks.run()
    await ScheduledMainActorTasks.runScheduled()
  }

  /// A production change that fails this test: the list does not scroll
  /// back to the bottom when the content of a list that follows the bottom
  /// stops to fit in view and the scroll view leaves the list away from the
  /// bottom.
  @Test func aFollowingListEndsAtTheBottomAfterItsContentGrowsPastTheView() async throws {
    let session = SessionModel.preview(transcript: [.user("Show me the plan.")])
    let anchors = ScrollAnchorManager()
    let window = Self.mount(session, anchors: anchors)
    let hosting = try #require(window.contentView)
    for _ in 0..<Self.passCount {
      await Self.step(hosting)
    }
    let scrollView = try #require(
      views(ofType: NSScrollView.self, in: hosting).max { $0.frame.height < $1.frame.height })
    // The answer starts short. The manager sends its scroll to the bottom
    // for the append on the next main-actor turn, and the list applies it
    // to the content that still fits in view.
    session.apply(.agentMessageChunk(TranscriptSearchTests.chunk("The plan.", id: Self.answerID)))
    hosting.layoutSubtreeIfNeeded()
    await ScheduledMainActorTasks.runScheduled()
    let missedAnchor = MissedBottomAnchor(scrollView: scrollView)

    session.apply(.agentMessageChunk(TranscriptSearchTests.chunk(Self.longText, id: Self.answerID)))
    await ScheduledMainActorTasks.runScheduled()
    for _ in 0..<Self.passCount {
      await Self.step(hosting)
    }

    try #require(missedAnchor.didPutBackTheAnchorMove)
    let distance = Self.distanceFromEnd(of: scrollView)
    #expect(abs(distance) <= Self.tolerance, "the list ends \(distance) pt above its end")
    withExtendedLifetime((window, missedAnchor)) {}
  }
}

/// Puts back the one move of the bottom anchor for size changes that comes
/// after the move to the top of the content, when the content of a list
/// grows past the part in view, as in the scroll trace of Testudo
/// (``ConversationGrowPastViewTests``).
@MainActor final class MissedBottomAnchor {
  /// The scroll view of the list.
  private let scrollView: NSScrollView

  /// The offset of the clip view at the top of the content, after the
  /// first move of the clip view with content taller than the part in view.
  private var topOffset: CGFloat?

  /// Whether the observer put back the move of the bottom anchor.
  private(set) var didPutBackTheAnchorMove = false

  /// The token of the observer of the clip view.
  private var token: NSObjectProtocol?

  /// Starts to observe the clip view of `scrollView`.
  ///
  /// - Parameter scrollView: The scroll view of the list.
  init(scrollView: NSScrollView) {
    self.scrollView = scrollView
    let clip = scrollView.contentView
    clip.postsBoundsChangedNotifications = true
    token = NotificationCenter.default.addObserver(
      forName: NSView.boundsDidChangeNotification, object: clip, queue: nil
    ) { [weak self] _ in
      MainActor.assumeIsolated { self?.clipDidMove() }
    }
  }

  isolated deinit {
    token.map(NotificationCenter.default.removeObserver)
  }

  /// Keeps the first move with tall content, and puts back the move after
  /// it.
  private func clipDidMove() {
    let clip = scrollView.contentView
    guard !didPutBackTheAnchorMove, let document = scrollView.documentView,
      document.frame.height > clip.bounds.height
    else { return }
    guard let topOffset else {
      topOffset = clip.bounds.origin.y
      return
    }
    didPutBackTheAnchorMove = true
    clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: topOffset))
    scrollView.reflectScrolledClipView(clip)
  }
}
