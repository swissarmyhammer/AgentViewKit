import EditorCommandsUI
import EditorStyle
import EditorSwiftUI
import FoundationModelsACPClient
import SwiftUI

/// The fixed values and the pure functions of ``ConversationView``.
///
/// A generic view type cannot hold a stored static property, so the values
/// are in this separate type.
public enum ConversationLayout {
  /// The accessibility identifier of the list of rows.
  public static let listIdentifier = "conversation-list"

  /// The accessibility identifier of the row that shows the earlier page.
  public static let loadEarlierIdentifier = "load-earlier-row"

  /// The accessibility identifier of a ``ConversationEmptyState``.
  public static let emptyStateIdentifier = "conversation-empty-state"

  /// The accessibility identifier of the title of a
  /// ``ConversationEmptyState``.
  public static let emptyStateTitleIdentifier = "conversation-empty-state-title"

  /// The accessibility identifier of the text view of the Markdown of the
  /// empty state (``ConversationEmptyState``). Its value is the Markdown.
  public static let emptyStateTextIdentifier = "conversation-empty-state-text"

  /// The default number of items on one page.
  public static let defaultPageSize = 200

  /// The smallest part of a row that must be in view before the list tells
  /// the ``ScrollAnchorManager`` that the row is visible.
  static let visibilityThreshold = 0.01

  /// The prefix of the ``BodyEvaluationCounter`` key of the list of the
  /// rows of a ``ConversationView``: one evaluation of the list makes its
  /// scroll modifiers and the `ForEach` of its rows again.
  static let listCounterKeyPrefix = "conversation-list-"

  /// The prefix of the ``BodyEvaluationCounter`` key of the records of the
  /// scroll offset of the list of a ``ConversationView``: one count for each
  /// action that SwiftUI runs to give the list a new offset.
  static let offsetCounterKeyPrefix = "conversation-offset-"

  /// The prefix of the ``BodyEvaluationCounter`` key of the binding of the
  /// scroll position of the list of a ``ConversationView``: one count for
  /// each body of the modifier that binds the position to the scroll view.
  static let positionCounterKeyPrefix = "conversation-position-"

  /// The ``BodyEvaluationCounter`` key of one counter of the conversation of
  /// a manager.
  ///
  /// Each counter of a conversation, such as the counter of the list
  /// (``listCounterKeyPrefix``) or of the pill
  /// (``ConversationPill/counterKeyPrefix``), gets its key from this
  /// function.
  ///
  /// - Parameters:
  ///   - prefix: The prefix of the counter.
  ///   - anchors: The manager of the conversation.
  /// - Returns: The key.
  static func counterKey(prefix: String, for anchors: ScrollAnchorManager) -> String {
    BodyEvaluationKey.make(prefix: prefix, object: anchors)
  }

  /// Adds one evaluation to the ``BodyEvaluationCounter`` count of one
  /// counter of the conversation of a manager.
  ///
  /// Each body of the conversation that counts its evaluations, such as the
  /// list (``listCounterKeyPrefix``) or the pill
  /// (``ConversationPill/counterKeyPrefix``), calls this function. The
  /// function makes the key with ``counterKey(prefix:for:)``. It does
  /// nothing in a release build.
  ///
  /// - Parameters:
  ///   - prefix: The prefix of the counter.
  ///   - anchors: The manager of the conversation.
  @MainActor static func noteEvaluation(prefix: String, for anchors: ScrollAnchorManager) {
    #if DEBUG
      noteEvaluation(key: counterKey(prefix: prefix, for: anchors))
    #endif
  }

  /// Adds one evaluation to the ``BodyEvaluationCounter`` count of a key.
  ///
  /// Each counter of the conversation adds its evaluations with this
  /// function, such as a modifier that holds a key made with
  /// ``counterKey(prefix:for:)``. It does nothing in a release build.
  ///
  /// - Parameter key: The key of the counter.
  @MainActor static func noteEvaluation(key: String) {
    #if DEBUG
      BodyEvaluationCounter.note(key)
    #endif
  }

  /// The SF Symbol name of the load-earlier row.
  static let loadEarlierSymbolName = AgentSymbol.loadEarlier

  /// The number of items that the list shows.
  ///
  /// - Parameters:
  ///   - count: The number of items in the thread.
  ///   - pageSize: The number of items on one page. A value less than one
  ///     counts as one.
  ///   - pageCount: The number of pages that the list shows. A value less
  ///     than one counts as one.
  /// - Returns: The number of the last items that the list shows, at most
  ///   `count`.
  public static func shownCount(count: Int, pageSize: Int, pageCount: Int) -> Int {
    let (limit, overflow) = max(pageSize, 1).multipliedReportingOverflow(by: max(pageCount, 1))
    return overflow ? max(count, 0) : min(max(count, 0), limit)
  }

  /// The number of pages that the list must show so that the item at
  /// `position` is in the list.
  ///
  /// - Parameters:
  ///   - position: The position of the item in the thread.
  ///   - count: The number of items in the thread.
  ///   - pageSize: The number of items on one page. A value less than one
  ///     counts as one.
  /// - Returns: The smallest page count that shows the item, at least one.
  public static func pageCount(toShow position: Int, count: Int, pageSize: Int) -> Int {
    let fromEnd = max(count - max(position, 0), 1)
    let size = max(pageSize, 1)
    return (fromEnd + size - 1) / size
  }

  /// The number of pages that the list shows after a scroll to an item.
  ///
  /// The list loads the earlier pages that the item needs, and keeps the
  /// pages that it already shows.
  ///
  /// - Parameters:
  ///   - position: The position of the item in the thread, or `nil` when
  ///     the thread does not hold the item.
  ///   - count: The number of items in the thread.
  ///   - pageSize: The number of items on one page. A value less than one
  ///     counts as one.
  ///   - shownPages: The number of pages that the list shows now.
  /// - Returns: The larger of `shownPages` and the page count that shows the
  ///   item, or `shownPages` when the thread does not hold the item.
  public static func pageCount(
    forScrollTo position: Int?, count: Int, pageSize: Int, shownPages: Int
  ) -> Int {
    guard let position else { return shownPages }
    return max(shownPages, pageCount(toShow: position, count: count, pageSize: pageSize))
  }

  /// The row key of the first item that the list loaded: the first item of
  /// the last pages that the list shows. Scroll to Top
  /// (``AgentCommandVerb/scrollToTop``) goes to this item, and does not load
  /// the earlier pages.
  ///
  /// - Parameters:
  ///   - shown: The entries that the list can show, with no hidden entry.
  ///   - pageSize: The number of items on one page. A value less than one
  ///     counts as one.
  ///   - pageCount: The number of pages that the list shows. A value less
  ///     than one counts as one.
  /// - Returns: The row key, or `nil` when `shown` is empty.
  static func firstLoadedRowKey(in shown: [TranscriptEntry], pageSize: Int, pageCount: Int) -> String? {
    let loaded = shownCount(count: shown.count, pageSize: pageSize, pageCount: pageCount)
    guard loaded > 0 else { return nil }
    return shown[shown.count - loaded].rowKey
  }

  /// Tells if the top edge of the content of the list is in view. With the
  /// fit state of the content, it tells if the list cannot move up
  /// (``ScrollAnchorManager/isAtTopEdge``). Scroll to Top does not jump
  /// then.
  ///
  /// - Parameters:
  ///   - offset: The vertical content offset of the scroll view, in points.
  ///     At the top edge, it is the negative of the top inset.
  ///   - topInset: The top content inset of the scroll view: the height of
  ///     the bars over the top of the list.
  ///   - tolerance: The largest distance, in points, from the top edge that
  ///     counts as the top edge (``ScrollAnchorManager/tolerance``).
  /// - Returns: `true` when the top edge of the content is in view.
  static func showsTopEdge(offset: CGFloat, topInset: CGFloat, tolerance: CGFloat) -> Bool {
    offset + topInset <= tolerance
  }

  /// Applies a scroll target of the ``ScrollAnchorManager`` to the scroll
  /// position of the list.
  ///
  /// A scroll to the bottom goes to the bottom edge of the content, so the
  /// position holds no view id. A scroll to an id that no element of the
  /// `ForEach` of the rows has makes SwiftUI search each element for that id
  /// in each layout pass (task ^48x2jb7). The position keeps the edge only
  /// until the list is at the bottom (``releaseBottomEdge(_:isNearBottom:)``).
  /// While it keeps the edge, SwiftUI applies the edge again in later layout
  /// passes. Such a pass can report no row in view, and the
  /// ``ScrollAnchorManager`` ignores a report with no row (^4yw9781), so the
  /// list stays pinned (^66has33).
  ///
  /// A scroll to an item puts the top of its row at the top edge of the part
  /// of the list in view.
  ///
  /// - Parameters:
  ///   - position: The scroll position of the list.
  ///   - target: The target.
  static func scroll(_ position: inout ScrollPosition, to target: ScrollAnchorTarget) {
    switch target {
    case .bottom:
      position.scrollTo(edge: .bottom)
    case .item(let id):
      scrollTo(&position, id: id, anchor: .top)
    }
  }

  /// Scrolls the list to the row with an id, with the given anchor.
  ///
  /// A scroll to an item (``scroll(_:to:)``) and the first scroll to the
  /// last row (``scrollToLastRow(_:rowKey:)``) use this scroll. Only the
  /// anchor of the two scrolls is different.
  ///
  /// - Parameters:
  ///   - position: The scroll position of the list.
  ///   - id: The id of the row.
  ///   - anchor: The point of the row that the scroll aligns with the same
  ///     point of the part of the list in view.
  static func scrollTo(_ position: inout ScrollPosition, id: String, anchor: UnitPoint) {
    position.scrollTo(id: id, anchor: anchor)
  }

  /// Removes the bottom edge, or the last row of the first scroll to the
  /// bottom, from the scroll position of the list when the list is at the
  /// bottom.
  ///
  /// SwiftUI applies an edge that the position keeps again in each later
  /// layout pass of the list. The offset of the list then follows the
  /// estimated height of the lazy stack, and that height follows the rows
  /// that the stack lays out at that offset. In the hosted window of
  /// `ThreadFloatingControlsHostedTests`, this cycle did not stop: each pass
  /// laid out other rows, each new row updated its EditorKit view, and the
  /// lazy stack queued one more update in the same flush of SwiftUI. Thus the
  /// main run loop did not go back to its wait (task ^48x2jb7).
  ///
  /// When the scroll to the edge is at the bottom, the position is set to
  /// positioned by the user. The position then keeps no edge, no id and no
  /// point, and SwiftUI applies no scroll in a later pass. A scroll that
  /// SwiftUI writes back after a scroll of the user has the same state. The
  /// list still follows the bottom while the manager is pinned, with the
  /// bottom anchor for a change of its size (`ConversationFollowAnchor`), and
  /// the manager sends a scroll to the bottom for each append.
  ///
  /// The first scroll to the bottom keeps the last row in the position
  /// (``scrollToLastRow(_:rowKey:)``), and SwiftUI applies that row again in
  /// later passes in the same way. When the position keeps that row, it is
  /// removed in the same way.
  ///
  /// A position that keeps no edge and not the row of the first scroll, such
  /// as a position at an item, does not change.
  ///
  /// - Parameters:
  ///   - position: The scroll position of the list.
  ///   - isNearBottom: Whether the end of the list is in the tolerance of
  ///     the manager.
  ///   - firstScrollRowKey: The row key of the last row that the first
  ///     scroll to the bottom went to, or `nil` when no such scroll is kept.
  static func releaseBottomEdge(
    _ position: inout ScrollPosition, isNearBottom: Bool, firstScrollRowKey: String? = nil
  ) {
    guard isNearBottom else { return }
    if let firstScrollRowKey, keepsRow(position, rowKey: firstScrollRowKey) {
      releaseFirstScrollRow(&position, rowKey: firstScrollRowKey)
      return
    }
    guard position.edge == .bottom else { return }
    position = positionOfUser(position)
  }

  /// The stack of the tiles of the list: the rows, and the status lines of
  /// the modelChanged notices. The tiles align at their leading edge, with
  /// the tile margin of the style between two tiles.
  ///
  /// The list (``ConversationView``), the status lines before the first
  /// entry, and the element of each row (`TranscriptRowElement`) use this
  /// one stack, so their tiles have the same spacing.
  ///
  /// - Parameters:
  ///   - style: The editor style that gives the tile margin.
  ///   - content: The tiles.
  /// - Returns: The stack of the tiles.
  static func tileStack<Content: View>(
    _ style: EditorStyle, @ViewBuilder content: () -> Content
  ) -> VStack<Content> {
    VStack(alignment: .leading, spacing: style.tile.margin, content: content)
  }

  /// A scroll position as a position of the user.
  ///
  /// SwiftUI applies the target of such a position in no later pass, so the
  /// list stays where it is. The release of the bottom edge
  /// (``releaseBottomEdge(_:isNearBottom:firstScrollRowKey:)``), the release
  /// of the row of the first scroll (``releaseFirstScrollRow(_:rowKey:)``) and
  /// a held write of the scroll view (`ConversationScrollPosition`) use this
  /// one rule.
  ///
  /// - Parameter position: The scroll position.
  /// - Returns: `position`, set to positioned by the user.
  static func positionOfUser(_ position: ScrollPosition) -> ScrollPosition {
    var kept = position
    kept.isPositionedByUser = true
    return kept
  }

  /// Whether the scroll position keeps the row of a row key as its target.
  ///
  /// - Parameters:
  ///   - position: The scroll position of the list.
  ///   - rowKey: The row key.
  /// - Returns: `true` when the target of `position` is the row of `rowKey`.
  static func keepsRow(_ position: ScrollPosition, rowKey: String) -> Bool {
    position.viewID(type: String.self) == rowKey
  }

  /// Applies the first scroll to the bottom of the list: a scroll to the
  /// bottom of the last row (task ^pc1w14d).
  ///
  /// At the first layout of a long transcript, the lazy stack measures only
  /// the first rows, and it gives each other row an estimated height. With a
  /// very tall first row, the estimate of one row can be taller than the
  /// view. The initial offset at the bottom then shows only the last row.
  /// The stack lays out that row, the estimated content height becomes less,
  /// and the list moves to the new bottom. In that pass, the stack lays out
  /// no row at the new bottom. A scroll to the bottom edge then goes to where
  /// the list already is, so no later pass comes, and the list shows no row.
  ///
  /// A scroll to the last row makes the stack lay out that row at its real
  /// place, and the rows before it then come into view. The id of the last
  /// row is the id of an element of the `ForEach` of the rows, so SwiftUI
  /// does not search the elements for it (task ^48x2jb7). The position keeps
  /// the row only until the list is at the bottom
  /// (``releaseBottomEdge(_:isNearBottom:firstScrollRowKey:)``). Each later
  /// scroll to the bottom goes to the bottom edge
  /// (``scroll(_:to:)``).
  ///
  /// The element of the last row holds the bottom row padding of the list
  /// (``TranscriptRowElement/isLast``), so the bottom of that element is the
  /// end of the content. The scroll then stops at the end of the content,
  /// as a scroll to the bottom edge does, and the padding stays in view
  /// between the last row and the bottom bar
  /// (`ThreadBarBannerOverlapHostedTests`).
  ///
  /// - Parameters:
  ///   - position: The scroll position of the list.
  ///   - rowKey: The row key of the last row.
  static func scrollToLastRow(_ position: inout ScrollPosition, rowKey: String) {
    scrollTo(&position, id: rowKey, anchor: .bottom)
  }

  /// Applies the first scroll to the bottom of the list (task ^pc1w14d).
  ///
  /// When the content is taller than the part of the list in view, the
  /// scroll goes to the last row (``scrollToLastRow(_:rowKey:)``). When the
  /// content fits in view, the scroll goes to the bottom edge, as each later
  /// scroll to the bottom does (``scroll(_:to:)``): the lazy stack then lays
  /// out each row, so the list cannot show an empty part. A scroll to the
  /// bottom of the last row of a short list moves the content past its
  /// start, and the accessibility frames of the rows are then not where the
  /// list draws them (`AgentItemFocusHostedTests`).
  ///
  /// - Parameters:
  ///   - position: The scroll position of the list.
  ///   - rowKey: The row key of the last row.
  ///   - contentFitsInView: Whether the content of the list fits in the part
  ///     of the list in view (``ConversationBottomGeometry/contentFitsInView``).
  /// - Returns: The row key that the position keeps, or `nil` for a scroll
  ///   to the bottom edge.
  static func scrollFirstTimeToBottom(
    _ position: inout ScrollPosition, rowKey: String, contentFitsInView: Bool
  ) -> String? {
    guard !contentFitsInView else {
      scroll(&position, to: .bottom)
      return nil
    }
    scrollToLastRow(&position, rowKey: rowKey)
    return rowKey
  }

  /// Removes the row of the first scroll to the bottom from the scroll
  /// position, when the position still keeps it, after a new last row came.
  ///
  /// The position is set to positioned by the user, so SwiftUI applies the
  /// row in no later pass. A position that keeps another target, such as
  /// the bottom edge or an item, does not change.
  ///
  /// - Parameters:
  ///   - position: The scroll position of the list.
  ///   - rowKey: The row key of the row of the first scroll.
  static func releaseFirstScrollRow(_ position: inout ScrollPosition, rowKey: String) {
    guard keepsRow(position, rowKey: rowKey) else { return }
    position = positionOfUser(position)
  }

  /// The accessibility value of the list.
  ///
  /// - Parameters:
  ///   - shown: The number of items that the list shows.
  ///   - count: The number of items in the thread.
  /// - Returns: "N of M items", with the form of the noun for the plural
  ///   category of M, such as "1 of 1 item".
  public static func listValue(shown: Int, count: Int) -> String {
    String(
      localized: "\(shown) of \(count) items", bundle: .module,
      comment: "The VoiceOver value of a thread: the items it shows of its items. The noun follows the second number.")
  }
}

extension EnvironmentValues {
  /// The number of items on one page of a ``ConversationView``.
  ///
  /// Set the value with ``SwiftUI/View/conversationPageSize(_:)``.
  @Entry public var conversationPageSize = ConversationLayout.defaultPageSize

  /// Whether a ``ConversationView`` shows its scroll-to-bottom pill over the
  /// bottom of its list.
  ///
  /// An ``AgentThreadView`` sets the value to `false`, and shows the pill in
  /// its floating controls, in one glass container with the composer.
  @Entry var conversationShowsPill = true

  /// The runner of the scroll geometry actions of a ``ConversationView``
  /// (``ConversationGeometryActions``).
  @Entry var conversationGeometryActions = ConversationGeometryActions.immediate
}

/// Runs each scroll geometry action of the list of a ``ConversationView``.
///
/// SwiftUI gives the geometry action and the visibility action of one
/// layout pass in an order that changes with the load of the machine. The
/// list must not depend on that order (card ^ewh617j). The product runs each
/// action at once (``immediate``). A test can hold the geometry actions and
/// run them after the visibility reports, so that the test forces the
/// order in which the reports come first.
struct ConversationGeometryActions {
  /// Runs an action, now or later.
  let run: (@escaping () -> Void) -> Void

  /// Runs each action at once.
  static let immediate = ConversationGeometryActions { $0() }
}

extension View {
  /// Sets the number of items on one page of each ``ConversationView`` in
  /// this subtree.
  ///
  /// The conversation shows the last page, and a row at the top that shows
  /// the page before it.
  ///
  /// - Parameter pageSize: The number of items on one page. A value less
  ///   than one counts as one.
  /// - Returns: A view that gives the page size to its subtree.
  public func conversationPageSize(_ pageSize: Int) -> some View {
    environment(\.conversationPageSize, pageSize)
  }
}

/// The scrolled list of the transcript of a `SessionModel` (plan.md §3.2,
/// §3.8, §8, §9 A).
///
/// A `ForEach` keyed on `TranscriptEntry.id` makes one ``ItemRow`` for each
/// entry near the part in view, in a virtual stack with the exact height of
/// all the rows (``TranscriptRowStack``, card ^kr7cx7b), so a row keeps its
/// identity when a pending user message gets its `messageId`. The list starts at the bottom, and it
/// follows new entries while the user reads the end. The scroll anchors use
/// the ``FoundationModelsACPClient/TranscriptEntry/ID/rowKey`` of each entry.
/// The view reports the rows in view to a ``ScrollAnchorManager``:
///
/// - While the manager is pinned to the bottom, each new item scrolls the
///   list to the end.
/// - While the manager is not pinned, a ``ScrollToBottomPill`` shows the
///   number of new items. A tap on the pill pins the list and scrolls to the
///   end.
///
/// The view shows only the last page of items, and a "Load Earlier" row at
/// the top that shows one more page. Set the page size with
/// ``SwiftUI/View/conversationPageSize(_:)``.
///
/// When the transcript has no entry, the view shows the `emptyState` slot.
/// The default slot is a ``ConversationEmptyState``. Set its Markdown content
/// with ``SwiftUI/View/conversationEmptyState(title:systemImage:markdown:)``.
///
/// The leading and the trailing edges of the content of the list line up
/// with the edges of the bars. The list pads its content on the leading and
/// the trailing edge by the bar inset that the host gives where it mounts the
/// view (`.barInsets()`), and on the top and the bottom edge by the row
/// padding of the style. Thus the leading edge of each row surface, such as a
/// message row or a tool call card, stands under the leading edge of the
/// bars. With no `.barInsets()`, the rows touch the leading and the trailing
/// edges of the view (^0er2xf6).
///
/// The view shows no state of the agent. The accessory row of the composer
/// shows it as one line (``DefaultPromptAccessory``), and a host with no
/// composer puts a ``StateBanner`` where it wants it. The list scrolls under
/// the bars of the host (EditorKit `style.md`, "Scroll under the bars"). The list asks for the soft scroll edge effect at
/// its top and bottom edges, so no window gives the opaque hard band. AppKit
/// makes the effect of an edge as tall as the whole inset of that edge. At
/// the top, the inset holds the toolbar and every bar above the list, so the
/// rows under that stack are washed out, and the fade is gradual only near
/// the top of the list. The user accepted this system look on 2026-10-23
/// (^22wbz12). The Show Error button of the banner scrolls to the last
/// `ErrorEntry` of the transcript. In an ``AgentThreadView``, the
/// banner is in the floating controls of the thread, and the view shows no
/// banner of its own.
///
/// The view sets ``ScrollAnchorManager/onScroll`` of the manager, so that a
/// ``ThreadMinimapView`` with no proxy can scroll the list.
///
/// The rows keep their EditorKit models in the ``CodeBlockModelCache`` of
/// the environment (`\.codeBlockModelCache`). When the host gives no cache,
/// the view gives its rows one cache of its own, with a limit
/// (``CodeBlockModelCache/threadLimit``). A row far from the rows in view
/// drops its editor (``LiveRowRange``), and its models stay in the cache. A
/// row that comes back thus does not make new models.
///
/// The rows and their height cache read the store of the expanded blocks
/// of the environment (`\.expandedBlocksStore`). When the host gives no
/// store, the view gives its rows a store of its own for each session
/// (``PerSessionStore``), so the rows still have their cached heights
/// and show still pictures while they move. An agent command scope of the
/// same session around the view gets that store too, so Expand All acts on
/// the rows. A store of the host wins.
///
/// The view is the scope of the transcript (``AgentKeyScope/transcript``):
/// the item scopes of the rows are in it. In an agent command scope, the
/// keys of Previous and Next Prompt bind there (``AgentKeymap``), and so
/// does the Copy role of Copy Message. Scroll to Top and Scroll to Bottom
/// have no key: Home and End stay the first and the last item. Scroll to Top
/// goes to the first loaded item, and does not load the earlier pages. The
/// scope
/// is no jump target and no nav stop, so the rows stay the targets.
public struct ConversationView<EmptyState: View>: View {
  /// The session model whose transcript the view shows.
  let session: SessionModel

  /// The manager that the host gave, or `nil`.
  let hostAnchors: ScrollAnchorManager?

  /// The view that shows when the transcript has no entry.
  let emptyState: EmptyState

  /// The manager that the view makes when the host gives none.
  @State private var ownAnchors = ScrollAnchorManager()

  /// The number of pages that the list shows.
  @State private var pageCount = 1

  /// The scroll position of the list, in a model of its own, so a write of
  /// SwiftUI to the position does not evaluate the list
  /// (``ConversationScrollPosition``).
  @State private var scrollPosition = ConversationScrollPosition()

  /// Whether the end of the list was in the tolerance of the manager at the
  /// last scroll geometry change.
  ///
  /// The list reads the value when only the rows in view change. SwiftUI
  /// can report the rows in view before the new geometry. Then the next
  /// geometry change corrects the pin state.
  @State private var isNearBottom = true

  /// The scroll of the kit that did not end: a scroll to the bottom, whose
  /// rows the virtual stack keeps mounted, a scroll to an item, until the
  /// list reports its row in view (``settleItemScroll(visible:)``), or none.
  /// The list starts at the bottom.
  @State private var scrollSettle = ConversationScrollSettle.initial

  /// Whether the list made its first scroll to the bottom.
  ///
  /// The first scroll to the bottom goes to the last row, and each later
  /// scroll to the bottom goes to the bottom edge
  /// (``ConversationLayout/scrollToLastRow(_:rowKey:)``, task ^pc1w14d).
  @State private var didFirstBottomScroll = false

  /// The row key of the last row that the first scroll to the bottom went
  /// to, while the scroll position keeps it, or `nil`.
  ///
  /// When the list is at the bottom, the geometry action removes that row
  /// from the scroll position
  /// (``ConversationLayout/releaseBottomEdge(_:isNearBottom:firstScrollRowKey:)``).
  @State private var firstScrollRowKey: String?

  /// Whether the content of the list was not taller than the part of the
  /// list in view at the last geometry action
  /// (``ConversationBottomGeometry/contentFitsInView``). Before the first
  /// action, the list takes that the content fits, so the first scroll goes
  /// to the bottom edge.
  @State private var contentFitsInView = true

  /// Whether the top edge of the content of the list was in view at the
  /// last action of its geometry (``ConversationLayout/showsTopEdge(offset:topInset:tolerance:)``).
  /// Before the first action, the list takes that the top edge is not in
  /// view, because a long list starts at the bottom. A list that fits gets
  /// its value from ``contentFitsInView``.
  @State private var topEdgeInView = false

  /// Whether the list is in its start: its first layouts, before its first
  /// scroll to the bottom (card ^mbzdaw3). In the start, the virtual stack
  /// mounts only the rows at the bottom, whatever offset a layout reports
  /// (``TranscriptMountPlan/startsAtBottom``), and a scroll geometry away
  /// from the bottom does not unpin the manager.
  ///
  /// A layout of the start can read the offset of a scroll view that is not
  /// at the bottom yet: a scroll view that is not in a window keeps its
  /// offset at zero, and SwiftUI moves it to the bottom only when the view
  /// goes into a window. The report of that layout gave the rows at the top,
  /// the stack made their editors, and the manager unpinned.
  ///
  /// The start ends at the first scroll that the list applies (to the
  /// bottom or to an item), at a live scroll of the user, and when the list
  /// appears with a manager that does not follow the bottom.
  @State private var isStarting = true

  /// The scroll geometry of the list that the layout gave last, and the
  /// geometry that the list took last (``takeGeometry()``, card ^ewh617j).
  @State private var bottomGeometry = ConversationGeometryRecord()

  /// The latest scroll offset of the list, which the virtual stack reads
  /// when it keeps the rows in view at their place after a height change.
  @State private var scrollOffset = TranscriptScrollOffset()

  /// The record of the free steps of the list: the moves of its content
  /// for which SwiftUI reports no live scroll phase (card ^5tkkb4g). No
  /// body reads it.
  @State private var unphased = TranscriptUnphasedScroll()

  /// The heights of the parts of the list under the bars of the thread:
  /// the virtual stack mounts the rows there too, so the glass of the bars
  /// shows them (card ^6fax5yx). Only the window of the stack reads it in a
  /// body, so a change does not evaluate the list.
  @State private var scrollInsets = TranscriptScrollInsetsModel()

  /// The rows that keep their EditorKit models: the rows in view and a
  /// margin on each side of them. A row far from them drops its models
  /// (task ^t9416x5).
  @State private var liveRows = LiveRowRange()

  /// The position of each row key of the transcript. Each report of the
  /// rows in view reads it, and it builds its dictionary again only after a
  /// change of the transcript (task ^q1fy0n2).
  @State private var rowIndex = TranscriptRowIndex()

  /// The motion of the rows, from the scroll phases of the list
  /// (``TranscriptMotionState``). While the rows move, they show their
  /// static forms (card ^9ync5h3). Only the rows that the list makes or
  /// shows in a live motion of the user, or in the end of such a motion,
  /// wait in the queue of the rows (card ^7625j1b).
  @State private var motion = TranscriptMotionState()

  /// The heights of the static forms of the rows (``TranscriptStaticRow``):
  /// the exact height of the cache of the rows, else the size of the real
  /// row at its last layout. The stack of the rows feeds the cache
  /// (``TranscriptRowHeightsFeed``). The view makes its own heights,
  /// unless it gets heights from a test
  /// (``init(session:anchors:frames:heights:emptyState:)``).
  @State private var rowHeights: TranscriptStaticRowHeights

  /// The queue of the rows that keep their static form at rest until the
  /// user interacts with them (``TranscriptRowMountQueue``, card ^7625j1b),
  /// and that gives the frame of the end of a live motion. The display link
  /// of the view drives it, unless the view gets a different source of
  /// frames (``init(session:anchors:frames:emptyState:)``).
  @State private var rowMounts: TranscriptRowMountQueue

  /// The command system of the thread, whose jump session keeps each row
  /// real.
  @Environment(\.agentCommandSystem) private var commandSystem

  /// The cache of the EditorKit models of the rows that the view makes
  /// when the host gives no cache. A row that leaves the live rows drops
  /// its editor, and its models stay in the cache, so the row does not make
  /// new models when it comes back (task ^3qvtsgh).
  @State private var ownModelCache = CodeBlockModelCache(limit: CodeBlockModelCache.threadLimit)

  /// The cache of the EditorKit models that the host gives, or `nil`.
  @Environment(\.codeBlockModelCache) private var hostModelCache

  /// The store of the expanded blocks of each session that the view makes
  /// when the host gives no store. Without a store, the rows have no height
  /// cache (cards ^3gqqhkw, ^tkd007j). A store keys its decisions by the
  /// row key of an entry, so a new session of the view does not read the
  /// decisions of the session before it, and a return to a session gets
  /// its decisions again.
  @State private var ownExpandedBlocks = PerSessionStore { ExpandedBlocksStore() }

  /// The store of the expanded blocks that the host gives, or `nil`.
  @Environment(\.expandedBlocksStore) private var hostExpandedBlocks

  /// The row that the list keeps in view after a change of the hidden
  /// entry kinds (``HiddenEntriesAnchor``).
  @State private var hiddenAnchor = HiddenEntriesAnchor()

  @Environment(\.conversationPageSize) private var pageSize
  @Environment(\.editorStyle) private var editorStyle

  /// The inset of the bottom bar from the edges of the list, which the host
  /// gives where it mounts the view (`.barInsets()`). The default is zero.
  /// The leading and the trailing values are also the horizontal margin of
  /// the content of the list (``listContentInsets``).
  @Environment(\.barInsets) private var barInsets

  /// Whether the list shows its own scroll-to-bottom pill
  /// (``SwiftUI/EnvironmentValues/conversationShowsPill``).
  @Environment(\.conversationShowsPill) private var showsPill

  /// The runner of the scroll geometry actions of the list
  /// (``ConversationGeometryActions``).
  @Environment(\.conversationGeometryActions) private var geometryActions

  /// The search hits of the thread around the view, or `nil` outside an
  /// ``AgentThreadView``. The view reveals the row of each hit that the
  /// search asks for, and marks the rows of the hits (TestudoApp D207 (f)).
  @Environment(\.transcriptSearch) private var search

  /// The kinds of the entries that the list hides
  /// (``SwiftUI/View/hiddenTranscriptEntries(_:)``). The list counts, pages,
  /// scrolls and reports only the shown entries.
  @Environment(\.hiddenTranscriptEntries) private var hiddenEntries

  /// Makes the list of the transcript of a session model with a custom empty
  /// state.
  ///
  /// - Parameters:
  ///   - session: The session model whose transcript the view shows.
  ///   - anchors: The manager that keeps the scroll position. With `nil`,
  ///     the view makes its own manager.
  ///   - emptyState: The view that shows when the transcript has no entry.
  public init(
    session: SessionModel,
    anchors: ScrollAnchorManager? = nil,
    @ViewBuilder emptyState: () -> EmptyState
  ) {
    self.init(session: session, anchors: anchors, frames: TranscriptDisplayLinkFrames(), emptyState: emptyState)
  }

  /// Makes the list of the transcript of a session model whose
  /// ``TranscriptRowMountQueue`` takes its frames from `frames`, and whose
  /// static rows take their heights from `heights`.
  ///
  /// A test gives a source that it steps by hand, so the test needs no
  /// clock (card ^7625j1b). A test gives the heights, so it can wait until
  /// the height cache of the rows knows the height of each row.
  ///
  /// - Parameters:
  ///   - session: The session model whose transcript the view shows.
  ///   - anchors: The manager that keeps the scroll position. With `nil`,
  ///     the view makes its own manager.
  ///   - frames: The frames that drive the queue of the rows.
  ///   - heights: The heights of the static forms of the rows.
  ///   - emptyState: The view that shows when the transcript has no entry.
  init(
    session: SessionModel,
    anchors: ScrollAnchorManager?,
    frames: any TranscriptFrameSource,
    heights: TranscriptStaticRowHeights = TranscriptStaticRowHeights(),
    @ViewBuilder emptyState: () -> EmptyState
  ) {
    self.session = session
    self.hostAnchors = anchors
    self.emptyState = emptyState()
    _rowMounts = State(initialValue: TranscriptRowMountQueue(frames: frames))
    _rowHeights = State(initialValue: heights)
  }

  /// The manager that the view uses.
  private var anchors: ScrollAnchorManager {
    hostAnchors ?? ownAnchors
  }

  /// The store of the expanded blocks that the view gives to its rows: the
  /// store of the host, or the store of the view for the session.
  private var expandedBlocks: ExpandedBlocksStore {
    hostExpandedBlocks ?? ownExpandedBlocks.value(for: session.sessionId)
  }

  /// The entries that the list shows: the transcript with no hidden entry
  /// (``SwiftUI/View/hiddenTranscriptEntries(_:)``).
  private var shownTranscript: [TranscriptEntry] {
    session.transcript.hiding(hiddenEntries)
  }

  /// The row key of the last shown entry, or `nil` when the list shows no
  /// entry.
  private var lastRowKey: String? {
    shownTranscript.last?.rowKey
  }

  /// The status lines of the modelChanged notices of the session, at their
  /// places in the shown entries.
  private var placements: ModelChangePlacements {
    ModelChangePlacements(notices: session.notices, transcript: session.transcript, hiding: hiddenEntries)
  }

  /// The position of the entry with a row key in the shown entries, from
  /// the row index (``TranscriptRowIndex``).
  ///
  /// - Parameter key: The row key of an entry.
  /// - Returns: The position, or `nil` when the list shows no entry with
  ///   `key`, such as a hidden entry.
  private func shownPosition(ofRowKey key: String) -> Int? {
    rowIndex.position(ofRowKey: key, in: session, hiding: hiddenEntries)
  }

  /// The transcript list, or the empty state when the transcript has no
  /// entry.
  ///
  /// When the filter hides each entry
  /// (``SwiftUI/View/hiddenTranscriptEntries(_:)``), the list still shows
  /// the status lines at the start, such as the line of a modelChanged
  /// notice. With no such line, the empty state shows.
  public var body: some View {
    let shown = shownTranscript
    let placements = placements
    // The bar gets the size of the proposal from the layout, and does not
    // measure the list on each frame of a scroll (^7q5zdsj).
    ProposalSizedLayout {
      if shown.isEmpty, session.transcript.isEmpty || placements.lines(at: .start).isEmpty {
        emptyState
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        list(count: shown.count, placements: placements)
      }
    }
    .environment(\.sessionModel, session)
    .environment(\.liveRowRange, liveRows)
    .environment(\.codeBlockModelCache, hostModelCache ?? ownModelCache)
    .environment(\.expandedBlocksStore, expandedBlocks)
    .modifier(
      ConversationExpandedBlocksHandoff(
        session: session, ownStore: hostExpandedBlocks == nil ? expandedBlocks : nil))
    // The text areas of the conversation have one selection. In a thread
    // view, the conversation uses the selection of the thread view.
    .threadTextSelection()
    .onChange(of: shown.last?.rowKey) {
      releaseFirstScrollRow()
      noteLastItem()
    }
    .onChange(
      of: ConversationLayout.firstLoadedRowKey(in: shown, pageSize: pageSize, pageCount: pageCount),
      initial: true
    ) { _, key in
      anchors.noteFirstLoadedItem(key)
    }
    // The manager can outlive the view, and a later list of the host can
    // feed it. The values of the loaded rows go with the view, and come
    // back when the same view shows again.
    .onAppear {
      anchors.noteFirstLoadedItem(
        ConversationLayout.firstLoadedRowKey(in: shown, pageSize: pageSize, pageCount: pageCount))
    }
    .onDisappear {
      anchors.forgetLoadedRows()
    }
    .onChange(of: pageCount) {
      anchors.restoreAnchor()
    }
    .onChange(of: hiddenEntries) {
      keepShownRowInView()
    }
    .onChange(of: search?.revealRequest, initial: true) {
      revealSearchHit()
    }
    // The transcript is the scope of its keys: Previous and Next Prompt
    // (`AgentKeymap`). Scroll to Top and Scroll to Bottom have no key. It
    // is no nav stop, so the rows stay the targets.
    .agentKeyScope(.transcript)
  }

  // MARK: - List

  /// The scrolled list of the last pages of the rows. The list shows at
  /// least one entry, or a status line at the start.
  ///
  /// - Parameters:
  ///   - count: The number of the shown entries.
  ///   - placements: The status lines of the modelChanged notices.
  /// - Returns: The list.
  private func list(count: Int, placements: ModelChangePlacements) -> some View {
    ConversationLayout.noteEvaluation(prefix: ConversationLayout.listCounterKeyPrefix, for: anchors)
    let shownCount = ConversationLayout.shownCount(
      count: count, pageSize: pageSize, pageCount: pageCount)
    let anchors = anchors
    return EditorScrollView {
      ConversationLayout.tileStack(editorStyle) {
        if shownCount < count {
          loadEarlierRow
        }
        // A line before the first entry shows only with the first page.
        if shownCount == count {
          startLines(placements.lines(at: .start))
        }
        rows(shownCount: shownCount, placements: placements)
      }
      // The list keeps the inset of its rows in its content, and gives no
      // content margin (^rgsq3k4): SwiftUI gives a content margin to the
      // AppKit scroll view as `contentInsets`, and the content insets of
      // the list are the heights of the bars above and below it.
      .padding(listContentInsets)
    }
    .accessibilityLabel(Text("Conversation", bundle: .module))
    .accessibilityValue(
      Text(ConversationLayout.listValue(shown: shownCount, count: count))
    )
    .accessibilityIdentifier(ConversationLayout.listIdentifier)
    // The soft edge, and never the hard one. With `.automatic`, AppKit picks
    // the effect from the window. TestudoApp measured the hard effect in the
    // detail column of its split view: an opaque band that hides the rows
    // under its bars (^ph0m0hf). The soft effect is as tall as the whole top
    // inset, so it still washes out the rows under a tall stack of bars and
    // fades only near the top of the list. The user accepted that system
    // look on 2026-10-23 (^22wbz12).
    .scrollEdgeEffectStyle(.soft, for: .vertical)
    .defaultScrollAnchor(.bottom, for: .initialOffset)
    .defaultScrollAnchor(.bottom, for: .alignment)
    .modifier(ConversationFollowAnchor(anchors: anchors))
    .modifier(
      ConversationScrollPositionBinding(
        position: scrollPosition, holdsWrites: rowsMoveLive,
        counterKey: ConversationLayout.counterKey(
          prefix: ConversationLayout.positionCounterKeyPrefix, for: anchors)))
    .onScrollTargetVisibilityChange(
      idType: String.self, threshold: ConversationLayout.visibilityThreshold
    ) { ids in
      takeGeometry()
      settleItemScroll(visible: ids)
      noteVisible(ids: ids)
    }
    .onScrollPhaseChange { _, phase in
      noteScrollPhase(phase)
    }
    .modifier(
      TranscriptScrollOffsetRecord(
        offset: scrollOffset, unphased: unphased, position: scrollPosition,
        counterKey: ConversationLayout.counterKey(
          prefix: ConversationLayout.offsetCounterKeyPrefix, for: anchors),
        onFreeStep: noteFreeStep))
    .onScrollGeometryChange(for: TranscriptScrollInsets.self) {
      TranscriptScrollInsets(top: $0.contentInsets.top, bottom: $0.contentInsets.bottom)
    } action: { _, insets in
      scrollInsets.value = insets
    }
    .environment(\.transcriptRowsMove, rowsMove)
    .environment(\.transcriptRowsMoveLive, rowsEnterLive)
    .environment(\.staticRowHeights, rowHeights)
    .environment(\.transcriptRowMounts, rowMounts)
    .background { TranscriptFrameAnchor(frames: rowMounts.frames) }
    .onChange(of: isJumping) { noteJump() }
    .onScrollGeometryChange(for: Bool.self) { geometry in
      ConversationLayout.showsTopEdge(
        offset: geometry.contentOffset.y, topInset: geometry.contentInsets.top, tolerance: anchors.tolerance)
    } action: { _, showsTopEdge in
      topEdgeInView = showsTopEdge
    }
    // The fit state starts at `true` and the top edge state at `false`, so
    // the manager has a value before the first geometry action: a list that
    // fits cannot move, and a long list starts at the bottom.
    .onChange(of: contentFitsInView || topEdgeInView, initial: true) { _, isAtTopEdge in
      anchors.noteTopEdge(isAtTopEdge)
    }
    .onScrollGeometryChange(for: ConversationBottomGeometry.self) { geometry in
      bottomGeometry.record(ConversationBottomGeometry(geometry, tolerance: anchors.tolerance))
    } action: { _, _ in
      geometryActions.run { takeGeometry() }
    }
    .overlay(alignment: .bottom) {
      // In an `AgentThreadView`, the pill is in the floating controls of the
      // thread, with the composer.
      if showsPill {
        ConversationPill(anchors: anchors)
          .padding(editorStyle.spacing.m)
      }
    }
    .onAppear {
      anchors.onScroll = { target in scroll(to: target) }
      anchors.noteTopEdge(contentFitsInView || topEdgeInView)
      anchors.noteLastItemChanged(to: lastRowKey)
      if !anchors.isPinnedToBottom {
        isStarting = false
      }
    }
    .accessibilityReadingScope()
  }

  /// Whether the rows show their static forms: the list moves, and no jump
  /// session of EditorKit is open (``TranscriptRowMotion``).
  private var rowsMove: Bool {
    TranscriptRowMotion.rowsMove(isMoving: motion.isMoving, isJumping: isJumping)
  }

  /// Whether the rows move in a live motion of the user, and no jump
  /// session of EditorKit is open. While the value is `true`, the elements
  /// of the rows take no hit test (``TranscriptRowsHitTest``).
  private var rowsMoveLive: Bool {
    TranscriptRowMotion.rowsMove(isMoving: motion.isLiveMoving, isJumping: isJumping)
  }

  /// Whether a row that the list makes now waits in the queue of the rows
  /// from its start: the rows move in a live motion of the user, or in the
  /// frame of the end of such a motion
  /// (``TranscriptMotionState/endsLiveMotion``), and no jump session of
  /// EditorKit is open. The rows read it as
  /// ``SwiftUI/EnvironmentValues/transcriptRowsMoveLive``.
  private var rowsEnterLive: Bool {
    TranscriptRowMotion.rowsMove(isMoving: motion.isLiveMoving || motion.endsLiveMotion, isJumping: isJumping)
  }

  /// Whether a jump session of EditorKit is open.
  private var isJumping: Bool {
    commandSystem?.accessibility.activeLayer?.kind == .jump
  }

  /// Mounts each row that waits in the queue, while a jump session is
  /// open, so the jump targets are the targets of the real views. The
  /// scroll position gets the new live state of the rows
  /// (``noteRowsMoveLive(isLiveMoving:)``).
  private func noteJump() {
    noteRowsMoveLive(isLiveMoving: motion.isLiveMoving)
    if isJumping {
      rowMounts.mountAll()
    } else {
      rowMounts.endMountAll()
    }
  }

  /// Records a new scroll phase of the list.
  ///
  /// A scroll of the user ends the wait for the row of an item scroll, and
  /// the wait of the manager for the new end after an append. A scroll of
  /// the kit has the animating phase or no phase. Each phase that is not
  /// idle moves the rows (``TranscriptRowMotion``). Only a scroll of the
  /// user is a live motion, in which the rows that come into the list wait
  /// in the queue of the rows (card ^7625j1b). The rows come to rest one
  /// frame after the end of a live motion (``TranscriptMotionState``): the
  /// queue of the rows gives that frame.
  ///
  /// - Parameter phase: The new scroll phase.
  private func noteScrollPhase(_ phase: ScrollPhase) {
    unphased.notePhase(phase)
    if TranscriptRowMotion.isLiveMotion(phase) {
      isStarting = false
      scrollSettle = .none
      anchors.noteScrollByUser()
    }
    if changeMotion({ $0.note(phase) }) {
      rowMounts.afterNextFrame { changeMotion { $0.endMotion() } }
    }
  }

  /// Records a free step of the list: a move of its content for which
  /// SwiftUI reports no live scroll phase (``TranscriptUnphasedScroll``,
  /// card ^5tkkb4g). A free step in the frame after a free step starts a
  /// live motion with no phase, and a step in that motion continues it.
  /// The view then watches the frames of the queue of the rows
  /// (``noteMotionFrame()``).
  private func noteFreeStep() {
    if unphased.noteStep(continuesMotion: motion.isUnphased) {
      changeMotion { $0.noteUnphasedMotion() }
    }
    rowMounts.afterNextFrame { noteMotionFrame() }
  }

  /// Records one frame of the watch of the free steps.
  ///
  /// The frame brings the rows to rest when a live motion ended in the
  /// frame before, as the frame of ``noteScrollPhase(_:)`` does: a free
  /// step can replace that frame. A frame with no free step ends a live
  /// motion with no phase (``TranscriptMotionState/endUnphasedMotion()``).
  /// The watch goes on while free steps come or a live motion ends.
  private func noteMotionFrame() {
    let stepped = unphased.noteFrame()
    if motion.endsLiveMotion {
      changeMotion { $0.endMotion() }
    } else if !stepped {
      changeMotion { _ = $0.endUnphasedMotion() }
    }
    if stepped || motion.endsLiveMotion {
      rowMounts.afterNextFrame { noteMotionFrame() }
    }
  }

  /// Changes the motion of the rows, and writes ``motion`` only when the
  /// value changes, so a change with no effect evaluates no view. The
  /// scroll position gets the new live state of the rows at once
  /// (``ConversationScrollPosition/rowsMoveLive``, card ^d0c0552).
  ///
  /// - Parameter change: The change of the motion.
  /// - Returns: The result of `change`.
  @discardableResult private func changeMotion<Result>(_ change: (inout TranscriptMotionState) -> Result) -> Result {
    var next = motion
    let result = change(&next)
    if next != motion {
      motion = next
      noteRowsMoveLive(isLiveMoving: next.isLiveMoving)
    }
    return result
  }

  /// Gives the scroll position whether the rows move in a live motion of
  /// the user now, so that the binding of the position holds a write of
  /// the scroll view that comes before the next body
  /// (``ConversationScrollPosition/rowsMoveLive``, card ^d0c0552).
  ///
  /// - Parameter isLiveMoving: Whether the motion of the rows is live.
  private func noteRowsMoveLive(isLiveMoving: Bool) {
    scrollPosition.rowsMoveLive = TranscriptRowMotion.rowsMove(isMoving: isLiveMoving, isJumping: isJumping)
  }

  /// Takes the scroll geometry that the layout gave last, when the list did
  /// not take it yet (card ^ewh617j).
  ///
  /// SwiftUI gives the geometry action and the visibility action of one
  /// layout pass in an order that changes with the load of the machine.
  /// When the part of the list in view comes back after a bar that was
  /// taller than the list, or when the bottom inset becomes less, the
  /// scroll view puts the top of the content in view. If the report of the
  /// rows at the top came before the geometry action, the report unpinned
  /// the manager, and the geometry action of the unpinned manager sent no
  /// scroll back to the bottom (``returnToBottom(from:to:)``). Thus the
  /// list stopped at the top, with the pill.
  ///
  /// So each of the two actions first takes the geometry of its layout
  /// (``ConversationGeometryRecord``): the visibility action before it
  /// tells the manager the rows, and the geometry action. The first action
  /// of a pass takes the change, and the second action finds no change.
  /// The list takes each geometry before the rows of the same layout, in
  /// each order of the actions.
  private func takeGeometry() {
    guard let change = bottomGeometry.take() else { return }
    geometryDidChange(change.old, change.new)
  }

  /// Records a new scroll geometry of the list.
  ///
  /// In the start of the list (``isStarting``), the action takes only the
  /// fit state of a geometry away from the bottom. After a change of the
  /// bars over the bottom of the list, the action can take only the fit
  /// state, and wait for a scroll back to the bottom
  /// (``returnToBottom(from:to:)``). The action removes a bottom edge that
  /// the scroll position keeps
  /// (``ConversationLayout/releaseBottomEdge(_:isNearBottom:firstScrollRowKey:)``).
  /// Near the end of the list, the first scroll to the bottom is done. A
  /// change of the near state goes to the manager, and a change of the fit
  /// state goes to ``contentFitsInView``.
  ///
  /// - Parameters:
  ///   - old: The geometry before the change.
  ///   - new: The geometry after the change.
  private func geometryDidChange(_ old: ConversationBottomGeometry, _ new: ConversationBottomGeometry) {
    if new.contentFitsInView != contentFitsInView {
      contentFitsInView = new.contentFitsInView
    }
    // The offset of a geometry that waits for the scroll back to the bottom
    // is not the place of the list after that scroll.
    guard !returnToBottom(from: old, to: new) else { return }
    // In the start, a geometry away from the bottom comes from a scroll view
    // that is not at the bottom yet (``isStarting``).
    guard !isStarting || new.isNearBottom else { return }
    ConversationLayout.releaseBottomEdge(
      &scrollPosition.value, isNearBottom: new.isNearBottom, firstScrollRowKey: firstScrollRowKey)
    if new.isNearBottom {
      firstScrollRowKey = nil
    }
    if new.isNearBottom != old.isNearBottom {
      noteVisible(ids: anchors.visibleIDs, isNearBottom: new.isNearBottom)
    }
    if old.isNearBottom, !new.isNearBottom {
      scrollSettle.leaveBottom()
    }
  }

  /// Scrolls the list to the bottom again when a change of the bars over
  /// the bottom of the list moves the list while it follows the bottom,
  /// after the first scroll to the bottom (card ^6cqgyfz).
  ///
  /// While a bar over the list is taller than the list, the scroll view has
  /// no part in view. When the bar gets its real height, the container of
  /// the scroll view grows in one geometry, and the bottom inset becomes less
  /// in the same or a later geometry. At these changes, the scroll view puts
  /// the top of the content in view, also with the bottom anchor for size
  /// changes (`ConversationFollowAnchor`) and with a bottom edge in the
  /// scroll position. With no new scroll, the list then stopped away from the
  /// bottom and unpinned, unless a later layout pass applied the row of the
  /// first scroll again.
  ///
  /// So when the part in view comes back, or when a change of the bottom
  /// inset leaves the list away from the bottom, the manager sends a scroll
  /// to the bottom edge after the layout pass of the change, and keeps its
  /// pin until the list reports the rows at the bottom
  /// (``ScrollAnchorManager/returnToBottom()``). Thus the reports of the
  /// rows at the top before the scroll do not unpin it. Before the first
  /// scroll to the bottom, the manager still sends that scroll, so this
  /// function does nothing.
  ///
  /// The list also scrolls to the bottom again when its content grows past
  /// the part in view (card ^92mm5yt). While the content is shorter than the
  /// part in view, SwiftUI puts it at the bottom with a tall top inset. When
  /// the content grows past the part in view, SwiftUI makes the top inset
  /// short again, and AppKit moves the clip view to the top of the content.
  /// The bottom anchor for size changes usually moves the list to the new
  /// bottom in the same update, but in the Testudo CI run 46575265729 it did
  /// not, and the scroll to the bottom of the append had already gone to the
  /// short content. The chat then showed the top of a long answer. The
  /// scroll view can report this change at the bottom and move the list to
  /// the top after the report, so the list asks for the scroll at each such
  /// change, near the bottom or not.
  ///
  /// - Parameters:
  ///   - old: The geometry before the change.
  ///   - new: The geometry after the change.
  /// - Returns: `true` when the list waits for a scroll to the bottom, so
  ///   the geometry action takes no more of `new`, whose offset the scroll
  ///   replaces.
  private func returnToBottom(from old: ConversationBottomGeometry, to new: ConversationBottomGeometry) -> Bool {
    let insetMovedList = old.bottomInset != new.bottomInset && !new.isNearBottom
    let contentGrewPastView = old.contentFitsInView && !new.contentFitsInView
    guard !old.hasPartInView || insetMovedList || contentGrewPastView, didFirstBottomScroll,
      anchors.followsBottom
    else {
      return false
    }
    anchors.returnToBottom()
    return true
  }

  /// The inset of the content of the list from the edges of the scroll view.
  ///
  /// The top inset is the row padding of the style. The leading and the
  /// trailing inset are the leading and the trailing value of
  /// ``barInsets``, so the leading edge of each row surface (a message row, a
  /// tool call card) stands under the leading edge of the bars (^0er2xf6).
  /// With no `.barInsets()`, the content has no horizontal inset.
  ///
  /// The content has no bottom inset. The element of the last row has the
  /// row padding of the style below it (``TranscriptRowElement/isLast``), so
  /// the bottom of that element is the end of the content. Thus the first
  /// scroll to the bottom, which goes to the bottom of the last element,
  /// stops at the end of the content, and the padding stays in view between
  /// the last row and the bottom bar (``ConversationLayout/scrollToLastRow(_:rowKey:)``).
  private var listContentInsets: EdgeInsets {
    EdgeInsets(
      top: editorStyle.rowPadding, leading: barInsets.leading, bottom: 0, trailing: barInsets.trailing)
  }

  /// The rows of the last `shownCount` entries.
  ///
  /// The row identity is `TranscriptEntry.id` (plan.md §3.8). The scroll
  /// target of each row is its text key, because the scroll anchors use
  /// text. The text key is ``ItemRow/id``, the same value that the
  /// accessibility identifier of the row holds, so a test can read the
  /// scroll target of a row from the accessibility tree.
  ///
  /// Each row gets its position, its liveness and its search mark
  /// (``TranscriptRowElement``).
  ///
  /// The status lines of the modelChanged notices placed after an entry
  /// follow the row of that entry (``ModelChangeNoticeView``). Thus a line
  /// whose entry is on a page that is not loaded shows when that page loads.
  ///
  /// Each element of the `ForEach` is one view: the row and its status lines
  /// in one ``TranscriptRowElement`` (task ^c4sg6gz). The virtual stack of
  /// the rows (``TranscriptRowStack``, card ^kr7cx7b) places one view for
  /// each element, and it mounts only the elements near the part in view.
  /// The element has the spacing of the list, so the rows and the lines keep
  /// their places. The scroll target is the element, because the scroll
  /// target layout reads the ids of its direct children.
  ///
  /// The stack mounts the row of a scroll to an item that did not end
  /// (``scrollSettle``), so the scroll finds the view of its id, and the
  /// rows at the bottom while a scroll to the bottom did not end.
  ///
  /// - Parameters:
  ///   - shownCount: The number of rows that the list shows.
  ///   - placements: The status lines of the modelChanged notices.
  /// - Returns: One view for each shown entry: its row, followed by its
  ///   status lines.
  private func rows(shownCount: Int, placements: ModelChangePlacements) -> some View {
    TranscriptRowStack(
      session: session, shownCount: shownCount, placements: placements, entersWhileMoving: rowsEnterLive,
      rowsMoveLive: rowsMoveLive,
      itemPosition: scrollSettle.itemID.flatMap(shownPosition(ofRowKey:)),
      keepsBottom: scrollSettle.keepsBottomRows, startsAtBottom: isStarting, anchors: anchors,
      position: scrollPosition,
      scrollOffset: scrollOffset,
      insets: scrollInsets, rowHeights: rowHeights)
  }

  /// The status lines of the modelChanged notices before the first entry,
  /// as one view above the first row.
  ///
  /// With no line, the view is absent, so the lazy stack gives no spacing
  /// above the first row.
  ///
  /// - Parameter lines: The lines, in arrival order.
  /// - Returns: A stack of the lines, or no view when `lines` is empty.
  @ViewBuilder private func startLines(_ lines: [ModelChangeLine]) -> some View {
    if !lines.isEmpty {
      ConversationLayout.tileStack(editorStyle) {
        TranscriptStatusLines(lines: lines)
      }
    }
  }

  /// The row at the top of the list that shows one more page.
  private var loadEarlierRow: some View {
    EditorButton(
      String(localized: "Load Earlier", bundle: .module), systemImage: ConversationLayout.loadEarlierSymbolName,
      look: .action, action: showEarlierPage
    )
    .frame(maxWidth: .infinity)
    .accessibilityAddTraits(.causesPageTurn)
    .accessibilityScrollAction { edge in
      loadEarlierRowDidScroll(to: edge)
    }
    .accessibilityIdentifier(ConversationLayout.loadEarlierIdentifier)
  }

  // MARK: - Actions

  /// Shows one more page, and keeps the first visible row in view.
  private func showEarlierPage() {
    anchors.saveAnchor()
    pageCount += 1
  }

  /// Records an accessibility scroll of the Load Earlier row. A scroll to
  /// the top edge shows one more page.
  ///
  /// - Parameter edge: The edge of the scroll.
  private func loadEarlierRowDidScroll(to edge: Edge) {
    guard edge == .top else { return }
    showEarlierPage()
  }

  /// Shows the page of the item with `id`, and scrolls the list to it.
  ///
  /// - Parameter id: The identifier of the item.
  private func showItem(_ id: String) {
    anchors.noteJump(to: id)
    scroll(to: .item(id))
  }

  /// Keeps the scroll anchor after a change of the hidden entry kinds
  /// (``SwiftUI/View/hiddenTranscriptEntries(_:)``): the list jumps to the
  /// first row in view that the new set still shows, as it does for a new
  /// page. A list that follows the bottom stays at the bottom.
  ///
  /// The change can remove the rows of most of the content. The scroll view
  /// then clamps the old offset to the new end, so a move of the offset by
  /// the height of the removed rows does not keep the row. The jump keeps
  /// the anchor of the manager, so the clamp does not pin the list to the
  /// bottom. With a height cache, the list can report the rows of the
  /// clamp before this action runs, so the row and the pin state come from
  /// before that report (``HiddenEntriesAnchor``).
  private func keepShownRowInView() {
    let shown = hiddenAnchor.takeKeptRow(hidden: hiddenEntries, anchors: anchors) {
      shownPosition(ofRowKey: $0) != nil
    }
    guard let shown else { return }
    showItem(shown)
  }

  /// Scrolls the list to the row of the search hit that the search of the
  /// thread asks for, and takes the request, so that a list that mounts
  /// again does not move to the hit again.
  ///
  /// The scroll loads the earlier pages when the row is not loaded
  /// (``scroll(to:)``).
  private func revealSearchHit() {
    guard let request = search?.takeRevealRequest() else { return }
    showItem(request.rowKey)
  }

  /// Applies a scroll target of the manager to the list.
  ///
  /// A scroll to the bottom goes to the end of the content, and not to the
  /// identifier of the last row. The end of the content honors the bottom
  /// inset of a bar over the list, such as the floating controls of an
  /// ``AgentThreadView``. A scroll to the last row by its identifier places
  /// the row from the estimated heights of the lazy stack. When the rows get
  /// their real heights in the same layout pass, that scroll can stop with
  /// the last rows under the bar (^92k32m0). The scroll position then holds
  /// the bottom edge and no view id (``ConversationLayout/scroll(_:to:)``).
  ///
  /// A scroll to an item puts the top of its row at the top edge of the
  /// part of the list in view, below the top bar. The first scroll places
  /// the row from estimated heights, so the list scrolls to the row again
  /// when it first reports the row in view (``scrollSettle``).
  ///
  /// - Parameter target: The target.
  private func scroll(to target: ScrollAnchorTarget) {
    isStarting = false
    switch target {
    case .bottom:
      scrollSettle = .bottom
      guard let lastRowKey else { return }
      if !didFirstBottomScroll {
        didFirstBottomScroll = true
        firstScrollRowKey = ConversationLayout.scrollFirstTimeToBottom(
          &scrollPosition.value, rowKey: lastRowKey, contentFitsInView: contentFitsInView)
        return
      }
    case .item(let id):
      pageCount = ConversationLayout.pageCount(
        forScrollTo: shownPosition(ofRowKey: id),
        count: shownTranscript.count,
        pageSize: pageSize, shownPages: pageCount)
      scrollSettle = .item(id)
    }
    ConversationLayout.scroll(&scrollPosition.value, to: target)
  }

  /// Removes the row of the first scroll to the bottom from the scroll
  /// position when a new last row comes (task ^pc1w14d).
  ///
  /// The first scroll keeps its row until the list is near the bottom
  /// (``ConversationLayout/releaseBottomEdge(_:isNearBottom:firstScrollRowKey:)``).
  /// With a bottom inset that is taller than the part of the list in view,
  /// a short list is never near the bottom, so the position keeps the row.
  /// After an append, SwiftUI then applies that row again in a later pass:
  /// the row is no longer the last row, so the list moves away from the
  /// bottom, and its report unpins the manager during a streamed turn
  /// (`ThreadFloatingControlsHostedTests`). So when the last row changes,
  /// the position no longer keeps the row of the first scroll. The scroll
  /// to the bottom for the append then goes to the bottom edge.
  private func releaseFirstScrollRow() {
    guard let key = firstScrollRowKey, key != lastRowKey else { return }
    firstScrollRowKey = nil
    ConversationLayout.releaseFirstScrollRow(&scrollPosition.value, rowKey: key)
  }

  /// Scrolls to the item of the last scroll to an item again, when `ids`
  /// holds its row for the first time after that scroll.
  ///
  /// The row is laid out when the list reports it in view, so this second
  /// scroll reads the real frame of the row and puts the row below the top
  /// bar. The list then waits for no other report.
  ///
  /// - Parameter ids: The identifiers of the rows in view, in any order.
  private func settleItemScroll(visible ids: [String]) {
    guard let id = scrollSettle.settleItem(visible: ids) else { return }
    ConversationLayout.scroll(&scrollPosition.value, to: .item(id))
  }

  /// Tells the manager and the live rows (``LiveRowRange``) which rows are
  /// in view.
  ///
  /// The view first tells the manager about a new last item
  /// (``noteLastItem()``). SwiftUI can call the visibility action of the list
  /// in the layout pass that shows a new row, before it calls the change
  /// action of ``lastRowKey``. The manager then read the new row as a row
  /// below its last item, so the report was not at the bottom, and it
  /// unpinned the manager during a streamed turn (^6y6ydyb).
  ///
  /// The report uses the last known value of ``isNearBottom``.
  ///
  /// - Parameter ids: The identifiers of the rows in view, in any order.
  private func noteVisible(ids: [String]) {
    hiddenAnchor.noteReport(hidden: hiddenEntries, anchors: anchors) { shownPosition(ofRowKey: $0) != nil }
    noteLastItem()
    // Each id gets its position one time from the index, and the sort
    // compares the stored positions.
    let positioned = ids.map { (id: $0, position: shownPosition(ofRowKey: $0)) }
    let positions = positioned.compactMap(\.position)
    liveRows.noteVisible(positions: positions)
    rowHeights.noteRowsInView(positions: positions)
    let sorted = positioned.sorted { ($0.position ?? 0) < ($1.position ?? 0) }.map(\.id)
    anchors.noteVisible(
      ids: sorted, distanceFromBottom: self.isNearBottom ? 0 : .greatestFiniteMagnitude)
  }

  /// Keeps a new value of ``isNearBottom``, and then tells the manager and
  /// the live rows which rows are in view (``noteVisible(ids:)``).
  ///
  /// - Parameters:
  ///   - ids: The identifiers of the rows in view, in any order.
  ///   - isNearBottom: Whether the end of the list is in the tolerance of
  ///     the manager.
  private func noteVisible(ids: [String], isNearBottom: Bool) {
    self.isNearBottom = isNearBottom
    noteVisible(ids: ids)
  }

  /// Tells the manager about a change to the last item, when the last item
  /// of the transcript is not the last item that the manager holds
  /// (``ScrollAnchorManager/lastItemID``).
  ///
  /// The change action of ``lastRowKey`` and each visibility report call
  /// this function, so the manager hears of each new last item one time,
  /// from whichever call comes first.
  private func noteLastItem() {
    let old = anchors.lastItemID
    let new = lastRowKey
    guard new != old else { return }
    guard let new else {
      anchors.noteLastItemChanged(to: nil)
      return
    }
    let keys = shownTranscript.map(\.rowKey)
    // With no old last item, each item is new. An old last item that the
    // thread removed gives no start: the change is not an append.
    let start: Int?
    if let old {
      start = shownPosition(ofRowKey: old).map { $0 + 1 }
    } else {
      start = keys.startIndex
    }
    guard let start, start < keys.endIndex else {
      anchors.noteLastItemChanged(to: new)
      return
    }
    anchors.noteAppended(ids: Array(keys[start...]))
  }
}

/// The default empty state of a ``ConversationView``: a
/// ``ConversationEmptyState`` with the large spacing step of the style as the
/// margin of its scroll content (``ConversationEmptyStateMargin``).
public typealias DefaultConversationEmptyState = ModifiedContent<ConversationEmptyState, ConversationEmptyStateMargin>

/// The layout of the default empty state slot of a ``ConversationView``: it
/// gives the empty state the large spacing step of the style as the margin
/// of its scroll content, with EditorStyle's `.scrollContentMargins(_:)`.
/// The empty state has no margin of its own (^rgsq3k4).
public struct ConversationEmptyStateMargin: ViewModifier {
  /// Makes the margin of the default empty state.
  public init() {}

  /// Gives `content` the margin of the default empty state.
  ///
  /// - Parameter content: The empty state.
  /// - Returns: The empty state with the margin of its scroll content.
  public func body(content: Content) -> some View {
    content.scrollContentMargins(\.spacing.l)
  }
}

extension ConversationView where EmptyState == DefaultConversationEmptyState {
  /// Makes the list of the transcript of a session model with the default
  /// empty state.
  ///
  /// The empty state has no margin of its own (^rgsq3k4), so the default
  /// slot gives it the large spacing step of the style. A custom empty state
  /// gets the margin that its host gives.
  ///
  /// - Parameters:
  ///   - session: The session model whose transcript the view shows.
  ///   - anchors: The manager that keeps the scroll position. With `nil`,
  ///     the view makes its own manager.
  public init(session: SessionModel, anchors: ScrollAnchorManager? = nil) {
    self.init(session: session, anchors: anchors, frames: TranscriptDisplayLinkFrames())
  }

  /// Makes the list of the transcript of a session model with the default
  /// empty state, whose ``TranscriptRowMountQueue`` takes its frames from
  /// `frames` (card ^7625j1b), and whose static rows take their heights
  /// from `heights`.
  ///
  /// - Parameters:
  ///   - session: The session model whose transcript the view shows.
  ///   - anchors: The manager that keeps the scroll position. With `nil`,
  ///     the view makes its own manager.
  ///   - frames: The frames that drive the queue of the rows.
  ///   - heights: The heights of the static forms of the rows.
  init(
    session: SessionModel, anchors: ScrollAnchorManager? = nil, frames: any TranscriptFrameSource,
    heights: TranscriptStaticRowHeights = TranscriptStaticRowHeights()
  ) {
    self.init(session: session, anchors: anchors, frames: frames, heights: heights) {
      ConversationEmptyState().modifier(ConversationEmptyStateMargin())
    }
  }
}

/// The scroll-to-bottom pill of a conversation.
///
/// The pill is a separate view, so that a change to the pin state evaluates
/// only this view and not the list. A ``ConversationView`` shows it over the
/// bottom of its list. An ``AgentThreadView`` shows it in its floating
/// controls.
///
/// The pill floats over the rows, so it blocks the bound clicks of the host
/// (`.blocksCommandClicks()`): an Option-click on the pill over a bound row
/// scrolls to the bottom and does not run the command of that row.
///
/// The button of the pill (``ConversationPillButton``) is always in the
/// view tree. While the list is pinned to the bottom, the pill hides the
/// button in place: the button is not visible, takes no click, is not in the
/// accessibility tree, is disabled, and its control scope is no target of
/// the EditorKit jump, navigation and commands
/// (``SwiftUI/View/agentControlTargetable(_:)``). The disabled state alone
/// does not remove the label: EditorKit reads the disabled state of a leaf
/// control from the accessibility tree, and the hidden button is not in
/// that tree. Thus a jump session gives the hidden button no label, and a
/// commit on its path lands nowhere. An unpin only changes these values, and it does not make the
/// button, its glass and its control scope again. Before this, each unpin
/// from the bottom made the whole button, and the scroll hitched (task
/// ^ts5hyjr, #scroll-perf). The hidden button keeps its size. The pill is in
/// an overlay, of the list or of the floating controls of a thread, so the
/// button does not change the layout around it.
///
/// The hidden button also has a scale of zero. In the floating controls of a
/// thread, the button is in a `GlassEffectContainer`. The container does the
/// hit test of the glass of each child, and `.allowsHitTesting(false)` and
/// an opacity of zero do not remove the glass from that hit test. Thus the
/// hidden glass took each click and each right click over the last row, and
/// the text of the last answer gave no context menu (task ^8nv3d2k). With a
/// scale of zero, the glass has no area, but the layout size of the button
/// does not change.
///
/// The button is in its own `GlassEffectContainer`, and the pill hides that
/// container. A glass container draws the label of each glass button in it,
/// and it does not apply the opacity or the scale of the views between it
/// and the button. Thus, in the container of the floating controls, the
/// hidden button drew its gray label "Scroll to Bottom" above the composer
/// of each thread that was pinned to the bottom (task ^ctzmqh3). The
/// opacity and the scale of the pill apply to the whole own container, so
/// the hidden pill draws nothing. The pill uses the SwiftUI
/// `GlassEffectContainer`, not the EditorKit `FloatingGlassContainer`: in
/// the container of the floating controls, a `FloatingGlassContainer` makes
/// no second container, and the hidden pill drew its label again
/// (`ConversationPillDrawTests`). The pill never shows or hides with an
/// insert or a removal, so its glass has no morph with the glass of the
/// composer that the own container could stop.
struct ConversationPill: View {
  /// The manager of the conversation.
  let anchors: ScrollAnchorManager

  /// The prefix of the ``BodyEvaluationCounter`` key of the body of a pill.
  static let counterKeyPrefix = "conversation-pill-"

  /// The prefix of the ``BodyEvaluationCounter`` key of the body of the
  /// button of a pill (``ConversationPillButton``).
  static let buttonCounterKeyPrefix = "scroll-pill-button-"

  /// The pill button in its glass container. The pill is hidden while the
  /// manager is pinned to the bottom.
  var body: some View {
    ConversationLayout.noteEvaluation(prefix: Self.counterKeyPrefix, for: anchors)
    let isHidden = anchors.isPinnedToBottom
    return GlassEffectContainer {
      ConversationPillButton(anchors: anchors)
    }
    .opacity(isHidden ? 0 : 1)
    .scaleEffect(isHidden ? 0 : 1)
    .allowsHitTesting(!isHidden)
    .accessibilityHidden(isHidden)
    .disabled(isHidden)
    .agentControlTargetable(!isHidden)
  }
}

/// The button of a ``ConversationPill``: a ``ScrollToBottomPill`` that shows
/// the number of new items of the manager, and pins the list on a tap.
///
/// The button is a separate view, so that it reads only the number of new
/// items, and not the pin state. Thus a change to the pin state does not
/// evaluate the button.
struct ConversationPillButton: View {
  /// The manager of the conversation.
  let anchors: ScrollAnchorManager

  /// The scroll-to-bottom pill with the number of new items. A click pins
  /// the manager to the bottom.
  var body: some View {
    ConversationLayout.noteEvaluation(prefix: ConversationPill.buttonCounterKeyPrefix, for: anchors)
    return ScrollToBottomPill(newItemCount: anchors.newItemsSinceUnpinned) {
      anchors.pinToBottom()
    }
    .blocksCommandClicks()
  }
}

/// The part of the scroll geometry of a ``ConversationView`` that its
/// geometry action reads: whether the end of the list is near, and the
/// height of the content.
///
/// The action tells the manager about a change of ``isNearBottom``. The
/// height is in the value so that the action also runs for a change of the
/// height alone: a bottom edge that the scroll position keeps moves the list
/// in such a pass, and the action then removes the edge
/// (``ConversationLayout/releaseBottomEdge(_:isNearBottom:firstScrollRowKey:)``).
/// A scroll of the user that keeps the height and the near state does not
/// run the action.
///
/// The synthesized equality compares all the properties. Thus a change of
/// the height alone runs the geometry action, and so does a change of the
/// part in view that changes the fit state.
struct ConversationBottomGeometry: Equatable {
  /// Whether the end of the list is in the tolerance of the manager.
  let isNearBottom: Bool

  /// Whether the content of the list is not taller than the part of the
  /// list in view, inside the insets of the bars. The first scroll to the
  /// bottom reads it (``ConversationLayout/scrollFirstTimeToBottom(_:rowKey:contentFitsInView:)``).
  let contentFitsInView: Bool

  /// The height of the content of the list, in points.
  ///
  /// Only the synthesized equality reads this value: a change of the height
  /// alone runs the geometry action. Do not remove it. Periphery does not
  /// see the read of the synthesized equality.
  // periphery:ignore
  let contentHeight: CGFloat

  /// Whether the scroll view of the list has a part in view: the height of
  /// its container is more than zero (card ^6cqgyfz).
  ///
  /// While a bar over the list is taller than the list, such as the bottom
  /// bar of a thread in the first layouts of a host, the container has no
  /// height. When the container grows again, the scroll view puts the top of
  /// the content in view (``ConversationView``, `returnToBottom(from:to:)`).
  let hasPartInView: Bool

  /// The bottom content inset of the scroll view of the list, in points:
  /// the height of the bars over the bottom of the list.
  let bottomInset: CGFloat

  /// Reads the value from the scroll geometry of the list.
  ///
  /// - Parameters:
  ///   - geometry: The scroll geometry of the list.
  ///   - tolerance: The largest distance, in points, from the end of the
  ///     content that counts as near the end (``ScrollAnchorManager/tolerance``).
  init(_ geometry: ScrollGeometry, tolerance: CGFloat) {
    isNearBottom = geometry.contentSize.height - geometry.visibleRect.maxY <= tolerance
    contentFitsInView = geometry.contentSize.height <= geometry.containerSize.height
    contentHeight = geometry.contentSize.height
    hasPartInView = geometry.containerSize.height > .zero
    bottomInset = geometry.contentInsets.bottom
  }

}

/// The scroll geometry of the list of a ``ConversationView`` that the
/// layout gave last, and the geometry that the list took last (card
/// ^ewh617j).
///
/// The transform of the scroll geometry records each geometry in the
/// layout, before SwiftUI runs the actions of that layout. The geometry
/// action and the visibility action of the list then take the change
/// (``take()``), in the order that SwiftUI gives. The first of them takes
/// it, so the list takes each change one time, and before the rows of the
/// same layout. The class is not observable: a record changes no body.
@MainActor final class ConversationGeometryRecord {
  /// The geometry that the layout gave last, or `nil` before the first
  /// layout.
  private(set) var latest: ConversationBottomGeometry?

  /// The geometry that the list took last, or `nil` before the first
  /// layout.
  private var taken: ConversationBottomGeometry?

  /// Makes a record with no geometry.
  init() {}

  /// Records a geometry of the layout.
  ///
  /// The first geometry is also the geometry that the list took: SwiftUI
  /// runs no action for the first value of a scroll geometry.
  ///
  /// - Parameter geometry: The geometry.
  /// - Returns: `geometry`, for the transform of the scroll geometry.
  func record(_ geometry: ConversationBottomGeometry) -> ConversationBottomGeometry {
    if taken == nil {
      taken = geometry
    }
    latest = geometry
    return geometry
  }

  /// Takes the change from the geometry that the list took last to the
  /// geometry that the layout gave last.
  ///
  /// - Returns: The two geometries, or `nil` when the layout gave no new
  ///   geometry since the last take.
  func take() -> (old: ConversationBottomGeometry, new: ConversationBottomGeometry)? {
    guard let latest, let taken, latest != taken else { return nil }
    self.taken = latest
    return (taken, latest)
  }
}

/// The scroll position of the list of a ``ConversationView`` (card
/// ^9ync5h3).
///
/// SwiftUI writes the scroll position while the user scrolls: the id of
/// the row at the top edge of the list changes each time a row passes that
/// edge. A `Binding` holds the value that it binds, so a view that makes the
/// binding of a state in its body reads that state. With the position as a
/// state of the list, each such write in a flick evaluated the body of the
/// list, and made its scroll modifiers and the `ForEach` of its rows again.
/// The model holds the position out of the list, and only
/// ``ConversationScrollPositionBinding`` reads it in a body.
///
/// Only a write of the list tells a change. The scroll view writes the
/// position back through ``binding`` while it applies a scroll request,
/// inside the update of SwiftUI. If that write told a change, the change
/// evaluated ``ConversationScrollPositionBinding`` again at once, in the same
/// update, and that evaluation gave the scroll view a new request: in a
/// hosted window the two did not stop, and the main thread was in a loop.
/// A state does not evaluate its readers in the update that writes it, so
/// a state of the list did not have this loop.
///
/// A `Binding` also keeps the value that it had when the body made it. Thus
/// the reader of the binding must make a new binding after a write of the
/// scroll view, or the next update of the reader gives the scroll view the
/// old position again, such as the row of the first scroll to the bottom:
/// at the end of a live scroll, the list then went back to the bottom.
/// ``ConversationScrollPositionBinding`` keeps each write of the scroll view
/// in a state of its own (``binding(noting:)``), so the write evaluates the
/// reader in a later update, as a state of the list did.
@MainActor @Observable final class ConversationScrollPosition {
  /// The position that the list and the scroll view wrote last.
  @ObservationIgnored private var stored = ScrollPosition(idType: String.self)

  /// The scroll position, for the list. A write of a different position
  /// tells a change, so ``ConversationScrollPositionBinding`` gives the new
  /// position to the scroll view.
  var value: ScrollPosition {
    get {
      access(keyPath: \.value)
      return stored
    }
    set {
      guard newValue != stored else { return }
      writeCount += 1
      withMutation(keyPath: \.value) { stored = newValue }
    }
  }

  /// The number of writes of the list that changed the position. No body
  /// reads it: the record of the free steps of the list reads it, so the
  /// scroll that a write applies is no free step (``TranscriptUnphasedScroll``,
  /// card ^5tkkb4g). A write of the scroll view through ``binding`` does not
  /// count.
  @ObservationIgnored private(set) var writeCount = 0

  /// Whether the rows move in a live motion of the user now. The list
  /// writes it at once when the motion changes, before the bodies of that
  /// update run again. No body reads it: the binding reads it at the time
  /// of each write of the scroll view (``binding(holdsWrites:noting:)``,
  /// card ^d0c0552).
  @ObservationIgnored var rowsMoveLive = false

  /// The binding of the position that the scroll view gets. A read of the
  /// binding is a read of ``value``, so a write of the list evaluates the
  /// reader again. A write through the binding keeps the position, tells
  /// no change, and goes to `note`. While the binding holds the writes, a
  /// write keeps a position of the user and goes to no note
  /// (``ConversationLayout/positionOfUser(_:)``).
  ///
  /// A held write keeps no row id as a request (card ^st3t0wb). In a flick,
  /// SwiftUI writes the row at the top edge as a position that the user did
  /// not set. A held write evaluates no reader, so at the end of the motion
  /// the reader gives the scroll view a new binding with the held position.
  /// The scroll view applied a row id in that binding as a scroll to the
  /// row, and the list jumped in the first frame of rest. A position of the
  /// user holds no request, so the list stays where the user left it.
  ///
  /// The binding also holds a write while ``rowsMoveLive`` is `true` at the
  /// time of the write (card ^d0c0552). A small wheel step at rest can move
  /// the clip view before SwiftUI reports a scroll phase. In one later
  /// update, the motion of the rows becomes live, and then SwiftUI writes
  /// the row at the top edge through the binding of the last body, which
  /// does not hold the writes. The model kept that row as a request, the
  /// next body gave it to the scroll view, and the scroll view scrolled the
  /// clip view back to the row: the step moved no row.
  ///
  /// - Parameters:
  ///   - holdsWrites: Whether the user moves the rows, so that a write of
  ///     the scroll view evaluates no reader, as the last body read it.
  ///   - note: Gets each position that the scroll view writes through the
  ///     binding, after the model keeps it, while the binding does not hold
  ///     the writes.
  /// - Returns: The binding.
  func binding(
    holdsWrites: Bool = false, noting note: @escaping (ScrollPosition) -> Void
  ) -> Binding<ScrollPosition> {
    access(keyPath: \.value)
    return Binding(
      get: { self.stored },
      set: { written in
        guard !holdsWrites, !self.rowsMoveLive else {
          self.stored = ConversationLayout.positionOfUser(written)
          return
        }
        self.stored = written
        note(written)
      })
  }
}

/// Binds the scroll position of a ``ConversationView`` to its scroll view,
/// and is the only view that reads the position in its body
/// (``ConversationScrollPosition``). A write of the list to the position
/// evaluates only this modifier, and not the list in its content. A write of
/// the scroll view evaluates only this modifier, in a later update, so the
/// scroll view then gets a binding that holds the position that it wrote.
///
/// While the user moves the rows (``holdsWrites``), a write of the scroll
/// view evaluates no body: SwiftUI writes the position each time a new row
/// comes to the top edge, and that body was the only body of a flick step
/// that mounts no row (card ^9ync5h3). The model keeps each write as a
/// position of the user, with no row id. When the live motion ends,
/// ``holdsWrites`` changes, so the modifier evaluates its body in the same
/// update as the list, and the scroll view gets a binding that holds no
/// request: the list stays where the user left it (card ^st3t0wb). A write
/// that comes after the motion became live, and before this body runs
/// again, is also held (``ConversationScrollPosition/rowsMoveLive``, card
/// ^d0c0552).
private struct ConversationScrollPositionBinding: ViewModifier {
  /// The scroll position of the list.
  let position: ConversationScrollPosition

  /// Whether the user moves the rows: a write of the scroll view then goes
  /// only to the model, and evaluates no body.
  let holdsWrites: Bool

  /// The ``BodyEvaluationCounter`` key of the body of the modifier
  /// (``ConversationLayout/positionCounterKeyPrefix``).
  let counterKey: String

  /// The position that the scroll view wrote last. A write changes the
  /// state, and not the model, so it evaluates this modifier in a later
  /// update of SwiftUI, and not in the update that writes it.
  @State private var scrollViewWrite = ScrollPosition(idType: String.self)

  func body(content: Content) -> some View {
    let _ = ConversationLayout.noteEvaluation(key: counterKey)
    // The body reads the state, so a write of the scroll view evaluates it.
    let _ = scrollViewWrite
    let holdsWrites = holdsWrites
    content.scrollPosition(position.binding(holdsWrites: holdsWrites) { scrollViewWrite = $0 })
  }
}

/// Records the scroll offset of the list of a ``ConversationView`` on each
/// frame of a scroll, for the virtual stack of its rows
/// (``TranscriptScrollOffset``), with no action of SwiftUI (card ^9ync5h3).
///
/// The transform of the scroll geometry writes the offset to the record,
/// which no body reads. It also records the geometry in the record of the
/// free steps (``TranscriptUnphasedScroll``, card ^5tkkb4g), and gives the
/// number of free steps, which changes only on a free step. Thus a scroll
/// step in a live phase runs no action for the offset: an action that
/// SwiftUI runs after the update of a frame is one more transaction of that
/// frame. Only a free step runs the action, which tells the list
/// (``onFreeStep``).
private struct TranscriptScrollOffsetRecord: ViewModifier {
  /// The record of the offset.
  let offset: TranscriptScrollOffset

  /// The record of the free steps of the list.
  let unphased: TranscriptUnphasedScroll

  /// The scroll position of the list, whose write count tells the scrolls
  /// of the list (``ConversationScrollPosition/writeCount``).
  let position: ConversationScrollPosition

  /// The ``BodyEvaluationCounter`` key of the actions of the offset
  /// (``ConversationLayout/offsetCounterKeyPrefix``).
  let counterKey: String

  /// Runs for each free step of the list.
  let onFreeStep: () -> Void

  func body(content: Content) -> some View {
    content.onScrollGeometryChange(for: Int.self) { geometry in
      offset.record(geometry)
      return unphased.record(TranscriptScrollSample(geometry, listWrites: position.writeCount))
    } action: { _, _ in
      ConversationLayout.noteEvaluation(key: counterKey)
      onFreeStep()
    }
  }
}

/// Keeps the end of the list in view when the size of the content changes,
/// only while the list follows the bottom.
///
/// A row that grows, such as a streamed message, keeps the end in view while
/// the manager is pinned to the bottom. After a jump to a row, the manager
/// keeps that row as its anchor, and a size change does not move the list
/// back to the bottom. The modifier reads the manager in its own body, so a
/// change to the pin state does not evaluate the list.
private struct ConversationFollowAnchor: ViewModifier {
  /// The manager of the conversation.
  let anchors: ScrollAnchorManager

  /// The content with the bottom anchor for size changes while the list
  /// follows the bottom (``ScrollAnchorManager/followsBottom``), and with no
  /// anchor otherwise.
  ///
  /// - Parameter content: The list.
  /// - Returns: The list with its size-change anchor.
  func body(content: Content) -> some View {
    content.defaultScrollAnchor(anchors.followsBottom ? .bottom : nil, for: .sizeChanges)
  }
}

#Preview("Conversation") {
  ConversationView(session: .previewSample)
    .barInsets()
}

#Preview("Empty conversation") {
  ConversationView(session: .preview())
    .barInsets()
}
