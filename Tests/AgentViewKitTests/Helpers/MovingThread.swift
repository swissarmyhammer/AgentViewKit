import AgentViewKitTestSupport
import AppKit
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// A ``ConversationView`` in a borderless window that is never ordered in,
/// with the steps of a scroll at rest and of a live scroll (card ^9ync5h3).
///
/// No window shows, and no window takes the focus. The host drives the
/// clip view of the list, and lays the list out synchronously after each
/// step. One pass of the main run loop follows each step at rest
/// (``PendingRunLoopBlocks``), so the list reports its rows in view.
@MainActor final class MovingThread {
  /// The distance of one scroll step at rest, in points: less than the
  /// height of the list, so each row comes into view one time.
  static let settleDistance: CGFloat = 200

  /// The session of the list.
  let session: SessionModel

  /// The manager of the list, which holds the rows in view.
  let anchors = ScrollAnchorManager()

  /// The window of the list. It is never ordered in.
  let window: NSWindow

  /// The host of the list.
  let hosting: NSView

  /// The scroll view of the list.
  let scrollView: NSScrollView

  /// The heights of the static forms of the rows of the list.
  let heights: TranscriptStaticRowHeights

  /// The scrolls to the bottom that the manager of the list sent.
  let bottomScrolls = BottomScrollRecord()

  /// The kinds of the entries that the list hides
  /// (``SwiftUI/View/hiddenTranscriptEntries(_:)``). A test changes the set
  /// to change the hidden entries of the list.
  let hiddenEntries: HiddenEntryKinds

  /// The command target of the agent command scope around the list, or
  /// `nil` before the first layout and for a list with no scope.
  let commandTargets = CommandTargetRecord()

  /// The width of the list. A change of it lays the list out at the new
  /// width in the next layout of the host, as one step of a width
  /// animation does.
  let width = ThreadWidth(AnswerTextHitTests.size.width)

  /// Shows the list of `session` at the bottom.
  ///
  /// - Parameter session: The session of the list.
  convenience init(session: SessionModel) throws {
    try self.init(session: session, frames: TranscriptDisplayLinkFrames())
  }

  /// Shows the list of `session` at the bottom, with the frames that drive
  /// the queue of its rows (``TranscriptRowMountQueue``, card ^7625j1b).
  ///
  /// With no `expandedBlocks`, the list uses the store that it makes
  /// itself, and has the height cache of that store.
  ///
  /// - Parameters:
  ///   - session: The session of the list.
  ///   - frames: The frames of the queue, such as ``ManualFrames``.
  ///   - expandedBlocks: The store of the expanded blocks of the rows that
  ///     the host gives, or `nil` (the default) for the store that the list
  ///     makes itself. With each store, the list has the height cache of
  ///     an ``AgentThreadView`` (``TranscriptRowHeights``).
  ///   - messageFooter: The footer of each message row, as the
  ///     `messageFooter` slot gives it, or `nil` (the default) for no
  ///     footer.
  ///   - barHeight: The height of a clear bar over the top and of a clear
  ///     bar over the bottom of the list (`.safeAreaBar`), as the header
  ///     and the composer of an ``AgentThreadView`` are, or zero (the
  ///     default) for no bars. The list goes on under the bars, and its
  ///     scroll view gets the heights of the bars as its content insets.
  ///   - pictureByteLimit: The most bytes of the bitmaps of the pictures of
  ///     the height cache. The default is the default of the cache.
  ///   - laysOutBeforeWindow: Whether the host lays the list out one time
  ///     before it puts the host in the window (the default), as
  ///     ``AnswerTextHitTests/mount(_:)`` does, or only in the window. In
  ///     a layout before the window, the scroll view keeps its offset at
  ///     zero, and SwiftUI moves it to the bottom when the host goes into
  ///     the window.
  ///   - hidden: The kinds of the entries that the list hides at its start.
  ///     The default hides no entry.
  ///   - isInCommandScope: Whether the host puts the agent command scope of
  ///     the session around the list (``SwiftUI/View/agentCommandScope(session:)``),
  ///     and records its target in ``commandTargets``. The default is
  ///     `false`.
  ///   - showsTiming: Whether each row shows the time line of its entry
  ///     (``SwiftUI/View/transcriptTiming(_:)``). The default is `false`.
  init(
    session: SessionModel, frames: any TranscriptFrameSource, expandedBlocks: ExpandedBlocksStore? = nil,
    messageFooter: MessageFooter? = nil, barHeight: CGFloat = .zero,
    pictureByteLimit: Int = TranscriptRowHeights.defaultPictureByteLimit, laysOutBeforeWindow: Bool = true,
    hidden: Set<TranscriptEntryKind> = [], isInCommandScope: Bool = false, showsTiming: Bool = false
  ) throws {
    self.session = session
    let heights = TranscriptStaticRowHeights(pictureByteLimit: pictureByteLimit)
    self.heights = heights
    let hiddenEntries = HiddenEntryKinds(hidden)
    self.hiddenEntries = hiddenEntries
    let conversation = ConversationView(session: session, anchors: anchors, frames: frames, heights: heights)
    let scoped = CommandScopeHost(
      session: session, isScoped: isInCommandScope, targets: commandTargets, content: conversation)
    let bars = HiddenEntriesHost(hidden: hiddenEntries, content: scoped)
      .environment(\.expandedBlocksStore, expandedBlocks)
      .environment(\.messageFooter, messageFooter)
      .environment(\.showsTranscriptTiming, showsTiming)
      .safeAreaBar(edge: .top) { Self.bar(height: barHeight) }
      .safeAreaBar(edge: .bottom) { Self.bar(height: barHeight) }
    let list = ThreadWidthHost(width: width, content: bars)
    window = laysOutBeforeWindow ? AnswerTextHitTests.mount(list) : Self.mountInWindow(list)
    hosting = try #require(window.contentView)
    scrollView = try #require(
      views(ofType: NSScrollView.self, in: hosting).max { $0.frame.height < $1.frame.height })
    bottomScrolls.observe(anchors)
  }

  /// A view with no animation at the ``AnswerTextHitTests/size`` of a
  /// thread, in a host that is in a borderless window before its first
  /// layout. The window is never ordered in.
  ///
  /// - Parameter view: The view.
  /// - Returns: The window. Its content view is the host of the view.
  private static func mountInWindow(_ view: some View) -> NSWindow {
    let size = AnswerTextHitTests.size
    let (hosting, window) = UnorderedWindow.mount(
      view.transaction { $0.disablesAnimations = true }.frame(width: size.width, height: size.height), size: size)
    hosting.layoutSubtreeIfNeeded()
    return window
  }

  /// A clear bar of a height, or no view for a height of zero, so a list
  /// with no bars has no content insets.
  ///
  /// - Parameter height: The height of the bar.
  /// - Returns: The bar.
  @ViewBuilder private static func bar(height: CGFloat) -> some View {
    if height > .zero {
      Color.clear.frame(height: height)
    }
  }

  /// Shows the list of `session` at the bottom with the height cache of an
  /// ``AgentThreadView``, and waits until the cache knows the exact height
  /// of each row.
  ///
  /// A row that the list makes in a live motion then shows its static form
  /// from its first frame, also when it was never real. The list does not
  /// need to show each row at rest before the motion. The rows that the
  /// list keeps from rest then do not decide which rows are static: SwiftUI
  /// keeps a number of rows out of view that changes with the work on the
  /// main actor, such as the work of other tests.
  ///
  /// The helper waits only for the computation of the cache
  /// (``TranscriptRowHeights/computeHeights(of:)``), not for the main-actor
  /// jobs of other tests. While the call waits for the
  /// worker, the main-actor jobs of the list that are ready run, and they
  /// can ask for a new layout of the list. Thus the host lays the list out
  /// again after the call (``settle()``), so the list is at rest.
  ///
  /// - Parameters:
  ///   - session: The session of the list.
  ///   - frames: The frames of the queue, such as ``ManualFrames``.
  ///   - messageFooter: The footer of each message row, as the
  ///     `messageFooter` slot gives it, or `nil` (the default) for no
  ///     footer.
  ///   - pictureByteLimit: The most bytes of the bitmaps of the pictures of
  ///     the height cache. The default is the default of the cache.
  ///   - hidden: The kinds of the entries that the list hides. The helper
  ///     waits only for the heights of the shown rows. The default hides no
  ///     entry.
  ///   - expandedBlocks: The store of the expanded blocks that the host
  ///     gives, or `nil` for the store that the list makes itself. The
  ///     default is a store from the host, as an ``AgentThreadView`` gives.
  ///   - isInCommandScope: Whether the host puts the agent command scope of
  ///     the session around the list. The default is `false`.
  ///   - showsTiming: Whether each row shows the time line of its entry
  ///     (``SwiftUI/View/transcriptTiming(_:)``). The cache knows its
  ///     height. The default is `false`.
  /// - Returns: The list, at rest.
  static func makeCached(
    session: SessionModel, frames: any TranscriptFrameSource, messageFooter: MessageFooter? = nil,
    pictureByteLimit: Int = TranscriptRowHeights.defaultPictureByteLimit, hidden: Set<TranscriptEntryKind> = [],
    expandedBlocks: ExpandedBlocksStore? = ExpandedBlocksStore(), isInCommandScope: Bool = false,
    showsTiming: Bool = false
  ) async throws -> MovingThread {
    let thread = try MovingThread(
      session: session, frames: frames, expandedBlocks: expandedBlocks, messageFooter: messageFooter,
      pictureByteLimit: pictureByteLimit, hidden: hidden, isInCommandScope: isInCommandScope,
      showsTiming: showsTiming)
    thread.settle()
    let cache = try #require(thread.heights.cache, "the list has no height cache")
    let shown = session.transcript.hiding(hidden)
    await cache.computeHeights(of: shown.map(\.rowKey))
    thread.settle()
    try #require(shown.allSatisfy { cache.knowsHeight(of: $0.id) }, "a row has no exact height")
    return thread
  }

  /// Waits until the list ends its start: the manager sends its first
  /// scroll to the bottom on a main-actor turn after the first layout, as
  /// in an app. Then lays the host out after the blocks of the main run
  /// loop that the layout added (``settle()``).
  ///
  /// In the start, the list mounts only the rows at the bottom, whatever
  /// offset its scroll view has (``TranscriptMountPlan/startsAtBottom``,
  /// card ^mbzdaw3). A test that moves the clip view must first wait for
  /// the end of the start.
  func finishStart() async {
    await ObservationWait.until { self.bottomScrolls.count > 0 }
    settle()
  }

  /// The row keys of the rows in view.
  var rowKeysInView: Set<String> {
    Set(anchors.visibleIDs)
  }

  /// Moves the clip view to `y` at rest, and lays the host out after the
  /// blocks of the main run loop that the layout added.
  ///
  /// - Parameter y: The new offset of the clip view.
  func scrollAtRest(to y: CGFloat) {
    moveClip(to: y)
    settle()
  }

  /// Moves the clip view of the list to the offset `y`, and tells the
  /// scroll view about the move. The host does not lay out.
  ///
  /// - Parameter y: The new offset of the clip view.
  private func moveClip(to y: CGFloat) {
    let clip = scrollView.contentView
    clip.scroll(to: NSPoint(x: clip.bounds.origin.x, y: y))
    scrollView.reflectScrolledClipView(clip)
  }

  /// Scrolls the list at rest from the bottom to the top and back, so each
  /// row was real one time and has the height of its layout, and the list
  /// reported its rows in view.
  func showEachRowAtRest() {
    let bottom = scrollView.contentView.bounds.origin.y
    let up = stride(from: bottom, through: .zero, by: -Self.settleDistance).dropFirst()
    let down = stride(from: .zero, through: bottom, by: Self.settleDistance)
    for y in Array(up) + [.zero] + Array(down) + [bottom] {
      scrollAtRest(to: y)
    }
  }

  /// Starts a live scroll of the list, so the rows move, and lays the host
  /// out after the blocks of the main run loop that the layout added.
  func startMoving() {
    postLiveScroll(NSScrollView.willStartLiveScrollNotification)
  }

  /// Ends the live scroll of the list, so the rows are at rest, and lays
  /// the host out after the blocks of the main run loop that the layout
  /// added.
  func stopMoving() {
    postLiveScroll(NSScrollView.didEndLiveScrollNotification)
  }

  /// Moves the offset of the list up by `distance` with no layout, and then
  /// ends the live scroll of the list, so the first layout at rest also
  /// brings the rows at the new offset into the list. Then lays the host
  /// out after the blocks of the main run loop that the layout added.
  ///
  /// - Parameter distance: The distance of the last move, in points.
  func stopMoving(afterMovingBy distance: CGFloat) {
    moveClip(to: scrollView.contentView.bounds.origin.y - distance)
    stopMoving()
  }

  /// Whether the hit test of the window at the center of the first
  /// EditorKit text view in view reaches the view of that text, as a click
  /// or a mouse move there does (``TextHitTest``). With no text view in
  /// view, the value is `false`.
  var hitReachesATextViewInView: Bool {
    guard let text = textViewsInView.first else { return false }
    return TextHitTest.reaches(TextHitTest.hit(in: hosting, atCenterOf: text), text: text, in: hosting)
  }

  /// Posts a live scroll notice of the scroll view of the list, and lays
  /// the host out after the blocks of the main run loop that the layout
  /// added.
  ///
  /// - Parameter name: The name of the live scroll notice.
  private func postLiveScroll(_ name: Notification.Name) {
    NotificationCenter.default.post(name: name, object: scrollView)
    settle()
  }

  /// Moves the offset of the list up by `distance`, and lays the host out
  /// synchronously. In a live scroll, the step also posts the live scroll
  /// notice of the step.
  ///
  /// - Parameters:
  ///   - distance: The distance of the step, in points.
  ///   - isLive: Whether the step is a step of a live scroll.
  func step(by distance: CGFloat, isLive: Bool) {
    moveClip(to: scrollView.contentView.bounds.origin.y - distance)
    if isLive {
      NotificationCenter.default.post(name: NSScrollView.didLiveScrollNotification, object: scrollView)
    }
    hosting.layoutSubtreeIfNeeded()
  }

  /// Scrolls the list at rest to the row of `key` on the path of a jump of
  /// the host (``ScrollAnchorManager/noteJump(to:)`` and the scroll of the
  /// manager to the item), lays the host out after the blocks of the main
  /// run loop that the layout added, waits until the manager reports the
  /// row in view, and lays the host out again in the same way. The wait
  /// ends at once when the layout gave the report. No live scroll starts, so the rows do not move in a live
  /// motion.
  ///
  /// - Parameter key: The row key of the entry to scroll to.
  func jumpAtRest(to key: String) async {
    anchors.noteJump(to: key)
    anchors.onScroll(.item(key))
    settle()
    await ObservationWait.until { self.anchors.visibleIDs.contains(key) }
    settle()
  }

  /// The number of EditorKit text views in the list.
  var textViewCount: Int {
    textViews.count
  }

  /// The EditorKit text views in the list.
  var textViews: [NSTextView] {
    views(ofType: NSTextView.self, in: hosting)
  }

  /// The EditorKit text views of the list whose frames are in the visible
  /// area of the scroll view.
  ///
  /// The count does not include the text views of the rows that the lazy
  /// stack keeps out of view. The number of those rows changes with the
  /// work on the main actor, such as the work of other tests, so a test
  /// that counts only the text views in view gets the same count each time.
  var textViewsInView: [NSTextView] {
    let visible = visibleRectInWindow
    return textViews.filter { $0.convert($0.bounds, to: nil).intersects(visible) }
  }

  /// The visible area of the scroll view, in the coordinates of the window.
  private var visibleRectInWindow: CGRect {
    let clip = scrollView.contentView
    return clip.convert(clip.bounds, to: nil)
  }

  /// The center of the visible area of the scroll view, in the
  /// coordinates of the window (card ^y4ym5m4).
  ///
  /// The list lays out its rows from data, so the row under the center at
  /// one offset is the same row in each run.
  var centerOfView: CGPoint {
    let visible = visibleRectInWindow
    return CGPoint(x: visible.midX, y: visible.midY)
  }

  /// Sends the mouse into the list at the first point, and then to each
  /// other point in order (``MouseMoves``), and lays the host out after
  /// the blocks of the main run loop that the layout added.
  ///
  /// - Parameter points: The places of the mouse, in the coordinates of
  ///   the window.
  func moveMouse(through points: [CGPoint]) throws {
    try MouseMoves.send(points, to: hosting, in: window)
    settle()
  }

  /// Lays the host out, runs the blocks of the main run loop that the
  /// layout added (``PendingRunLoopBlocks``), and lays the host out again,
  /// so the list reports its rows in view.
  func settle() {
    hosting.layoutSubtreeIfNeeded()
    PendingRunLoopBlocks.run()
    hosting.layoutSubtreeIfNeeded()
  }
}

/// The kinds of the entries that the list of a ``MovingThread`` hides.
///
/// The value is observable, so a change of ``kinds`` changes the hidden set
/// of the list in its next layout.
@MainActor @Observable final class HiddenEntryKinds {
  /// The kinds of the hidden entries.
  var kinds: Set<TranscriptEntryKind>

  /// Makes the value.
  ///
  /// - Parameter kinds: The kinds of the hidden entries.
  init(_ kinds: Set<TranscriptEntryKind>) {
    self.kinds = kinds
  }
}

/// A view that hides the entries of the kinds of a ``HiddenEntryKinds`` in
/// its content (``SwiftUI/View/hiddenTranscriptEntries(_:)``).
private struct HiddenEntriesHost<Content: View>: View {
  /// The kinds of the hidden entries.
  let hidden: HiddenEntryKinds

  /// The content.
  let content: Content

  var body: some View {
    content.hiddenTranscriptEntries(hidden.kinds)
  }
}

/// The command target of the agent command scope around the list of a
/// ``MovingThread``.
@MainActor final class CommandTargetRecord {
  /// The target, or `nil` before the first layout of the scope.
  var target: AgentCommandTarget?
}

/// A view that puts the agent command scope of its session around its
/// content, when the host asks for one, and records the target of the
/// scope.
private struct CommandScopeHost<Content: View>: View {
  /// The session of the scope.
  let session: SessionModel

  /// Whether the view puts the scope around its content.
  let isScoped: Bool

  /// The record that gets the target of the scope.
  let targets: CommandTargetRecord

  /// The content.
  let content: Content

  var body: some View {
    if isScoped {
      content
        .background(CommandTargetProbe(targets: targets))
        .agentCommandScope(session: session)
    } else {
      content
    }
  }
}

/// A view with no content that records the command target of its
/// environment.
private struct CommandTargetProbe: View {
  /// The record that gets the target.
  let targets: CommandTargetRecord

  /// The command target of the scope around the view.
  @Environment(\.agentCommandTarget) private var target

  var body: some View {
    Color.clear
      .onChange(of: target.map(ObjectIdentifier.init), initial: true) {
        targets.target = target
      }
  }
}

/// The count of the scrolls to the bottom that the manager of a
/// ``MovingThread`` sent to its list.
///
/// The list sends its first scroll to the bottom on a main-actor turn after
/// its first layout. A test waits for that event with
/// `ObservationWait.until` on ``count``, with no clock.
@MainActor @Observable final class BottomScrollRecord {
  /// The number of scrolls to the bottom.
  private(set) var count = 0

  /// Makes a record with no scroll.
  init() {}

  /// Counts each scroll to the bottom that `anchors` sends from now on,
  /// and gives each scroll to the closure that the list set.
  ///
  /// - Parameter anchors: The manager of the list.
  func observe(_ anchors: ScrollAnchorManager) {
    let send = anchors.onScroll
    anchors.onScroll = { [weak self] target in
      send(target)
      if target == .bottom {
        self?.count += 1
      }
    }
  }
}

/// The SwiftUI drawing layers of a host that need display: the layers whose
/// content the next frame draws again (card ^9ync5h3).
///
/// SwiftUI draws text, shapes and images that stand among AppKit views into
/// drawing layers (`CGDrawingLayer`, `RBDrawingLayer`). A drawing layer
/// that SwiftUI marks for display draws its content again, such as its
/// text: the main-thread cost of the flick trace. ``drawPending(in:)`` draws
/// each such layer and records it, so the next call reports only the layers
/// that were marked after it. The layers of AppKit views are not counted.
enum PendingLayerDraws {
  /// The end of the class name of each SwiftUI drawing layer.
  static let drawingLayerSuffix = "DrawingLayer"

  /// Tells if a layer is a SwiftUI drawing layer.
  ///
  /// - Parameter layer: The layer.
  /// - Returns: `true` when the class name of the layer ends with
  ///   ``drawingLayerSuffix``.
  static func isSwiftUIDrawing(_ layer: CALayer) -> Bool {
    String(describing: type(of: layer)).hasSuffix(drawingLayerSuffix)
  }

  /// Draws each SwiftUI drawing layer of the tree of `root` that needs
  /// display.
  ///
  /// - Parameter root: The root layer.
  /// - Returns: The identity of each drawing layer of the tree, and whether
  ///   it needed display.
  @MainActor static func drawPending(in root: CALayer) -> [ObjectIdentifier: Bool] {
    var layers: [ObjectIdentifier: Bool] = [:]
    var pending = [root]
    while let layer = pending.popLast() {
      if isSwiftUIDrawing(layer) {
        layers[ObjectIdentifier(layer)] = layer.needsDisplay()
        layer.displayIfNeeded()
      }
      pending.append(contentsOf: layer.sublayers ?? [])
    }
    return layers
  }
}

/// The width of the list of a ``MovingThread``.
///
/// The value is observable, so a change of ``value`` changes the width of
/// the list in its next layout.
@MainActor @Observable final class ThreadWidth {
  /// The width, in points.
  var value: CGFloat

  /// Makes the value.
  ///
  /// - Parameter value: The width, in points.
  init(_ value: CGFloat) {
    self.value = value
  }
}

/// A view that gives its content the width of a ``ThreadWidth``.
private struct ThreadWidthHost<Content: View>: View {
  /// The width of the content.
  let width: ThreadWidth

  /// The content.
  let content: Content

  var body: some View {
    content.frame(width: width.value)
  }
}
