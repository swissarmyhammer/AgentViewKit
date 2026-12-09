import CoreGraphics
import Observation

/// A position that ``ScrollAnchorManager`` asks the thread list to scroll to.
public enum ScrollAnchorTarget: Equatable, Sendable {
  /// The end of the list.
  case bottom

  /// The item with this identifier.
  case item(String)
}

/// Keeps the scroll position of the thread list (plan.md §8).
///
/// The list feeds the manager from `onScrollTargetVisibilityChange` through
/// ``noteVisible(ids:distanceFromBottom:)``, and tells it about each new item
/// through ``noteAppended(ids:)``. The manager does not read absolute scroll
/// offsets.
///
/// - While the list shows its last item, the manager is pinned to the bottom,
///   and each append scrolls the list to the new end.
///   Until the list shows the new end, a report of the old end does not
///   unpin the list. Only a report above the old end, or a report after a
///   scroll of the user (``noteScrollByUser()``), unpins it.
/// - While the user reads earlier items, the manager is unpinned, counts the
///   new items for the scroll-to-bottom pill, and does not move the list.
/// - ``requestScrollToBottom()`` sends at most one scroll for each main-actor
///   tick, so a stream of appends does not start a scroll for each chunk.
/// - ``saveAnchor()`` and ``restoreAnchor()`` keep the first visible item in
///   view across a list update.
///
/// The manager sends each scroll to its ``onScroll`` closure. The list applies
/// the target to its scroll position.
@MainActor
@Observable
public final class ScrollAnchorManager {
  /// The default tolerance, in points.
  public static let defaultTolerance: CGFloat = 24

  /// The largest distance, in points, from the bottom edge of the last item
  /// to the bottom edge of the viewport at which the list is at the bottom.
  public let tolerance: CGFloat

  /// `true` while the list shows its last item.
  ///
  /// A list with no item is pinned.
  public private(set) var isPinnedToBottom = true

  /// The identifier that ``saveAnchor()`` or ``noteJump(to:)`` kept, or
  /// `nil` when no anchor is kept.
  public private(set) var anchorID: String?

  /// `true` while the list follows the bottom: the manager is pinned to the
  /// bottom (``isPinnedToBottom``) and keeps no anchor (``anchorID``).
  ///
  /// After a jump to a row, the manager keeps that row as its anchor, and
  /// the list does not move back to the bottom, also while it is pinned.
  /// ``ConversationView`` reads this value for its bottom anchor for size
  /// changes, and before it scrolls back to the bottom after a change of
  /// the bars over the list.
  var followsBottom: Bool {
    isPinnedToBottom && anchorID == nil
  }

  /// The identifiers of the items in view, in the order that the list gave.
  ///
  /// After ``noteJump(to:)``, the value is the item of the jump, until the
  /// list reports a set of rows with that item, the user scrolls the list
  /// (``noteScrollByUser()``), or the manager sends a scroll to the bottom.
  /// After a long jump, a lazy list can report the rows of one or more
  /// layout passes before it placed the item, also the rows at the bottom,
  /// and then not report again until the next scroll. The manager does not
  /// keep the rows of these reports. Thus ``saveAnchor()`` and the jump
  /// commands start from the item of the jump, and a wait for the item in
  /// view ends at the jump.
  public private(set) var visibleIDs: [String] = [] {
    didSet { untrackedVisibleIDs = visibleIDs }
  }

  /// The same value as ``visibleIDs``, for a read that Observation does not
  /// track.
  ///
  /// The availability of the jump commands reads it. The menu-bar mirror of
  /// EditorKit evaluates the availability in its body, so a tracked read
  /// builds the whole menu bar again at each change of the rows in view, at
  /// the start and the end of each flick (card ^xvc9wg2).
  @ObservationIgnored private(set) var untrackedVisibleIDs: [String] = []

  /// The number of items appended since the list became unpinned.
  ///
  /// The scroll-to-bottom pill shows this count. The count is zero while the
  /// list is pinned.
  public private(set) var newItemsSinceUnpinned = 0

  /// The closure that gets each scroll target.
  @ObservationIgnored public var onScroll: (ScrollAnchorTarget) -> Void

  /// The identifier of the last item in the list, or `nil` for an empty list.
  ///
  /// The value is the last item that ``noteAppended(ids:)`` or
  /// ``noteLastItemChanged(to:)`` gave. The list reads it to tell whether
  /// the manager already knows the last item of the transcript.
  @ObservationIgnored private(set) var lastItemID: String?

  /// The identifier of the first item that the list loaded, or `nil` when
  /// the list did not report it.
  ///
  /// A ``ConversationView`` loads only the last pages of a long thread. It
  /// gives the first item of these pages through
  /// ``noteFirstLoadedItem(_:)``. Scroll to Top
  /// (``AgentCommandVerb/scrollToTop``) goes to this item, and does not
  /// load the earlier pages. The value is `nil` also when the list shows no
  /// item, such as when the host hides each entry
  /// (``reportsFirstLoadedItem`` tells the two cases apart), and after the
  /// view goes away (``forgetLoadedRows()``). The read is not tracked: the menu-bar mirror of EditorKit evaluates the availability of
  /// the verb in its body (card ^xvc9wg2).
  @ObservationIgnored private(set) var firstLoadedItemID: String?

  /// `true` after the list gave its first loaded item through
  /// ``noteFirstLoadedItem(_:)``, also when it gave `nil`.
  ///
  /// A list of the host can feed the manager and give no first loaded item.
  /// Such a list shows each item of the transcript.
  @ObservationIgnored private(set) var reportsFirstLoadedItem = false

  /// `true` while the list cannot move up: its content fits in the part of
  /// the list in view, or the top edge of its content is in view.
  ///
  /// A ``ConversationView`` gives the value through
  /// ``noteTopEdge(_:)``. Scroll to Top does not jump while it is `true`,
  /// so that no jump keeps an anchor that no scroll clears. The read is not
  /// tracked.
  @ObservationIgnored private(set) var isAtTopEdge = false

  /// The item of the last jump, until a report of rows with the item, a
  /// scroll of the user or a scroll to the bottom that the manager sends,
  /// or `nil` when the manager does not wait for the rows of a jump.
  @ObservationIgnored private var jumpItemID: String?

  /// `true` after ``pinToBottom()`` pinned an unpinned list, until the list
  /// reports rows at the bottom or the user jumps to an item.
  ///
  /// While this value is `true`, a report of rows that are not at the bottom
  /// does not unpin the list. Such a report comes from a layout pass before
  /// the list moved to the bottom, for example after the pill goes away.
  @ObservationIgnored private var waitsForBottomReport = false

  /// The rows at the end of the list that a pinned manager follows, from the
  /// last item before an append to the new last item, until the list
  /// reports rows at the bottom. The value is empty when the manager waits
  /// for no new end.
  ///
  /// After an append, the manager sends its scroll to the new end on the
  /// next main-actor tick, and the list applies the scroll in a later layout
  /// pass. Before that pass, the list still shows the old end, and it can
  /// report those rows: a visibility report, or a geometry change of the
  /// taller content. The order of these reports and of the scroll changes
  /// with the load of the machine. While the last visible row of a report
  /// is one of these rows, the report does not unpin the list (task
  /// ^fmaanyq). The scroll that the manager sent moves the list to the new
  /// end.
  @ObservationIgnored private var followedEndIDs: [String] = []

  /// The task that sends the requested scroll to the bottom, or `nil` when no
  /// scroll is requested.
  @ObservationIgnored private var pendingScroll: Task<Void, Never>?

  /// Makes a manager.
  ///
  /// - Parameters:
  ///   - tolerance: The largest distance, in points, from the bottom edge of
  ///     the last item to the bottom edge of the viewport at which the list is
  ///     at the bottom.
  ///   - onScroll: The closure that gets each scroll target.
  public init(
    tolerance: CGFloat = ScrollAnchorManager.defaultTolerance,
    onScroll: @escaping (ScrollAnchorTarget) -> Void = { _ in }
  ) {
    self.tolerance = tolerance
    self.onScroll = onScroll
  }

  /// Cancels the requested scroll.
  isolated deinit {
    pendingScroll?.cancel()
  }

  // MARK: - Visibility

  /// Records the items in view, and sets ``isPinnedToBottom``.
  ///
  /// The list is at the bottom when it has no item, or when the last visible
  /// identifier is the last item and `distanceFromBottom` is at most
  /// ``tolerance``. A change to pinned sets ``newItemsSinceUnpinned`` to zero
  /// and clears ``anchorID``.
  ///
  /// After ``noteJump(to:)``, a report replaces ``visibleIDs`` only when it
  /// includes the item of the jump. A report without the item comes from a
  /// layout pass before the list placed the item, also when it is at the
  /// bottom. After such reports, the list can send no report of the item
  /// (CI run 45924309592). The wait for the item ends at the first report
  /// with the item, at ``noteScrollByUser()``, at the next jump, and when
  /// the manager sends a scroll to the bottom. Each report still sets the
  /// pin state. A report equal to ``visibleIDs``, such as the report of a
  /// scroll geometry change, changes only the pin state. The manager does
  /// not write ``visibleIDs`` for such a report (task ^q1fy0n2,
  /// #scroll-perf).
  ///
  /// After ``pinToBottom()`` pins an unpinned list, a report that is not at
  /// the bottom does not unpin the list, until the first report at the
  /// bottom or the next ``noteJump(to:)``. The press on the pill changes the
  /// layout of the list before the list moves, and the list can then report
  /// its old rows again.
  ///
  /// After an append while pinned, a report whose last visible row is the
  /// old last item or a row that came after it does not unpin the list,
  /// until the first report at the bottom, the next ``noteJump(to:)`` or
  /// the next ``noteScrollByUser()``. Such a report comes from a layout pass
  /// before the list applied the scroll to the new end. A report whose last
  /// visible row is above the old last item ends this wait, and unpins the
  /// list.
  ///
  /// A report with no identifier, for a list that has items, changes
  /// nothing. The list sends such a report when its bars are taller than its
  /// viewport, and the bottom scroll puts the rows under the top bar. An
  /// unpin would then show the scroll-to-bottom pill, the pill would change
  /// the height of the bars, the rows would come back in view, and the
  /// layout of the thread would not end (^4yw9781).
  ///
  /// - Parameters:
  ///   - ids: The identifiers of the items in view, from
  ///     `onScrollTargetVisibilityChange`.
  ///   - distanceFromBottom: The distance, in points, from the bottom edge of
  ///     the last visible item to the bottom edge of the viewport.
  public func noteVisible(ids: [String], distanceFromBottom: CGFloat = 0) {
    guard !ids.isEmpty || lastItemID == nil else { return }
    let isAtBottom = isAtBottom(visibleIDs: ids, distanceFromBottom: distanceFromBottom)
    let isNewReport = ids != visibleIDs
    if isNewReport, acceptsReport(of: ids) {
      visibleIDs = ids
      jumpItemID = nil
    }
    if isAtBottom {
      waitsForBottomReport = false
    }
    let showsFollowedEnd = showsFollowedEnd(visibleIDs: ids)
    if isAtBottom || !showsFollowedEnd {
      followedEndIDs = []
    }
    setPinned(isAtBottom || waitsForBottomReport || showsFollowedEnd)
  }

  /// Records items that the list appended.
  ///
  /// While pinned, the manager requests a scroll to the new end, and a
  /// report of the old end does not unpin the list until the list reports
  /// rows at the bottom (see ``noteVisible(ids:distanceFromBottom:)``).
  /// While unpinned, it adds the count of `ids` to
  /// ``newItemsSinceUnpinned``.
  ///
  /// - Parameter ids: The identifiers of the new items, in list order. An
  ///   empty array does nothing.
  public func noteAppended(ids: [String]) {
    guard let last = ids.last else { return }
    if isPinnedToBottom {
      followNewEnd(from: lastItemID, to: ids)
    }
    lastItemID = last
    if isPinnedToBottom {
      requestScrollToBottom()
    } else {
      newItemsSinceUnpinned += ids.count
    }
  }

  /// Records a new last item that the list did not append, such as after a
  /// removal or a clear.
  ///
  /// The call does not add to ``newItemsSinceUnpinned``. While pinned, the
  /// manager requests a scroll to the new end, and waits for it as after
  /// ``noteAppended(ids:)``. An empty list is pinned.
  ///
  /// - Parameter id: The identifier of the last item, or `nil` for an empty
  ///   list.
  public func noteLastItemChanged(to id: String?) {
    let old = lastItemID
    lastItemID = id
    guard let id else {
      followedEndIDs = []
      setPinned(true)
      return
    }
    if isPinnedToBottom, id != old {
      followNewEnd(from: old, to: [id])
      requestScrollToBottom()
    }
  }

  /// Records the first item that the list loaded, after a change of the
  /// items or of the loaded pages.
  ///
  /// The call sends no scroll and does not change the pin.
  ///
  /// - Parameter id: The identifier of the first loaded item, or `nil` for
  ///   a list with no item.
  func noteFirstLoadedItem(_ id: String?) {
    firstLoadedItemID = id
    reportsFirstLoadedItem = true
  }

  /// Records whether the list can move up (``isAtTopEdge``).
  ///
  /// The call sends no scroll and does not change the pin.
  ///
  /// - Parameter isAtTopEdge: `true` when the content fits in the part of
  ///   the list in view, or when the top edge of the content is in view.
  func noteTopEdge(_ isAtTopEdge: Bool) {
    self.isAtTopEdge = isAtTopEdge
  }

  /// Clears the values that a ``ConversationView`` gave about its loaded
  /// rows, after the view goes away: ``firstLoadedItemID``,
  /// ``reportsFirstLoadedItem`` and ``isAtTopEdge``.
  ///
  /// A later list of the host that feeds the same manager and gives no first
  /// loaded item shows each item of the transcript. Without this call, Scroll
  /// to Top uses the stale item of the gone view, and the stale top edge
  /// stops the jump. The call sends no scroll and does not change the pin.
  func forgetLoadedRows() {
    firstLoadedItemID = nil
    reportsFirstLoadedItem = false
    isAtTopEdge = false
  }

  // MARK: - Scroll

  /// Requests a scroll to the end of the list.
  ///
  /// The manager sends ``ScrollAnchorTarget/bottom`` one time on the next
  /// main-actor tick. The requests before that tick send nothing more.
  public func requestScrollToBottom() {
    guard pendingScroll == nil else { return }
    pendingScroll = Task { [weak self] in
      guard !Task.isCancelled else { return }
      self?.sendPendingScroll()
    }
  }

  /// Pins the list to the bottom and requests a scroll to the end, after the
  /// user taps the scroll-to-bottom pill.
  ///
  /// The call sets ``isPinnedToBottom`` to `true`, sets
  /// ``newItemsSinceUnpinned`` to zero, and clears the kept anchor. Then it
  /// calls ``requestScrollToBottom()``.
  ///
  /// When the list was unpinned, the manager keeps the pin until the list
  /// reports rows at the bottom (see ``noteVisible(ids:distanceFromBottom:)``).
  /// Thus the pill does not come back while the list moves. When the list was
  /// pinned, the call starts no wait: a list at the bottom can send no new
  /// report, and the pin must not stay after the user scrolls up.
  public func pinToBottom() {
    waitsForBottomReport = !isPinnedToBottom
    anchorID = nil
    setPinned(true)
    requestScrollToBottom()
  }

  /// Requests a scroll to the end of the list after a change of the bars
  /// over the list moved a pinned list away from the bottom, and keeps the
  /// pin until the list reports rows at the bottom (card ^6cqgyfz).
  ///
  /// The list calls this function only when a report follows the scroll:
  /// when the part of the list in view comes back after a bar that was
  /// taller than the list, when a change of the bottom bar left the list
  /// away from the bottom, or when the content grew past the part of the
  /// list in view (card ^92mm5yt). Until the scroll moves the list to the bottom, the
  /// list reports the rows at the top of its content, and such a report does
  /// not unpin the list (see ``noteVisible(ids:distanceFromBottom:)``). The
  /// manager sends the scroll on the next main-actor tick, after the layout
  /// pass of the change (``requestScrollToBottom()``): a scroll that the list
  /// applied in that pass was lost when the scroll view took the new insets.
  /// An unpinned manager does not change and requests nothing.
  func returnToBottom() {
    guard isPinnedToBottom else { return }
    waitsForBottomReport = true
    requestScrollToBottom()
  }

  /// Records that the user started a scroll of the list, such as with the
  /// trackpad, the scroll wheel or the scroller.
  ///
  /// The call ends the wait for the new end after an append (see
  /// ``noteVisible(ids:distanceFromBottom:)``). Thus each later report that
  /// is not at the bottom unpins the list. The list calls this function
  /// from its scroll phase, and only for a phase that the user starts. A
  /// scroll of the kit does not call it.
  ///
  /// The call also ends the wait for the rows of a jump (see
  /// ``noteVisible(ids:distanceFromBottom:)``): the user moves the list away
  /// from the item, so the next report replaces ``visibleIDs``.
  public func noteScrollByUser() {
    followedEndIDs = []
    jumpItemID = nil
  }

  // MARK: - Anchor

  /// Keeps the first visible item as the anchor, before a list update.
  ///
  /// With no visible item, the manager keeps no anchor.
  public func saveAnchor() {
    anchorID = visibleIDs.first
  }

  /// Keeps `id` as the anchor, after the user picks an item to go to.
  ///
  /// The caller scrolls the list to the item. The manager sends no scroll.
  /// The call cancels a scroll to the bottom that ``requestScrollToBottom()``
  /// requested and did not send yet, so that this scroll does not move the
  /// list away from the item. A later ``restoreAnchor()`` keeps the item in
  /// view across a list update. The Show Error button of the state banner of
  /// ``ConversationView`` and of ``AgentThreadView``, the thread minimap and
  /// the jump commands call this function.
  ///
  /// The call also sets ``visibleIDs`` to the item, and the manager waits
  /// for the rows of the jump (see ``noteVisible(ids:distanceFromBottom:)``).
  /// Thus a ``saveAnchor()`` right after the jump, such as for a Load
  /// Earlier press, keeps the item as the anchor.
  ///
  /// The jump ends the wait for the rows at the bottom that
  /// ``pinToBottom()`` can start, so that the reports of the jump can unpin
  /// the list.
  ///
  /// - Parameter id: The identifier of the item that the user picked.
  public func noteJump(to id: String) {
    anchorID = id
    visibleIDs = [id]
    jumpItemID = id
    waitsForBottomReport = false
    followedEndIDs = []
    pendingScroll?.cancel()
    pendingScroll = nil
  }

  /// Scrolls back to the kept anchor, after a list update, and clears it.
  ///
  /// While pinned, the list follows the bottom, so the manager clears the
  /// anchor and sends no scroll to it.
  public func restoreAnchor() {
    guard let anchor = anchorID else { return }
    anchorID = nil
    guard !isPinnedToBottom else { return }
    onScroll(.item(anchor))
  }

  // MARK: - Private

  /// Tells if the list is at the bottom.
  ///
  /// - Parameters:
  ///   - visibleIDs: The identifiers of the items in view.
  ///   - distanceFromBottom: The distance, in points, from the bottom edge of
  ///     the last visible item to the bottom edge of the viewport.
  /// - Returns: `true` when the list has no item, or when it shows its last
  ///   item in the tolerance.
  private func isAtBottom(visibleIDs: [String], distanceFromBottom: CGFloat) -> Bool {
    guard let lastItemID else { return true }
    return visibleIDs.last == lastItemID && distanceFromBottom <= tolerance
  }

  /// Starts or extends the wait for the new end after a change of the last
  /// item while pinned.
  ///
  /// With no old last item, the list showed no end yet, so the manager
  /// starts no wait.
  ///
  /// - Parameters:
  ///   - oldLastID: The last item before the change, or `nil`.
  ///   - newIDs: The new items at the end, in list order.
  private func followNewEnd(from oldLastID: String?, to newIDs: [String]) {
    guard let oldLastID else { return }
    if followedEndIDs.isEmpty {
      followedEndIDs = [oldLastID]
    }
    followedEndIDs.append(contentsOf: newIDs)
  }

  /// Tells if the last visible row of a report is one of the rows of the
  /// new end that the manager waits for (``followedEndIDs``).
  ///
  /// - Parameter visibleIDs: The identifiers of the items in view.
  /// - Returns: `true` when the manager waits for a new end, and the last
  ///   identifier of `visibleIDs` is one of its rows.
  private func showsFollowedEnd(visibleIDs: [String]) -> Bool {
    guard let last = visibleIDs.last else { return false }
    return followedEndIDs.contains(last)
  }

  /// Tells if a new report of the rows in view replaces ``visibleIDs``.
  ///
  /// The function does not change state.
  /// ``noteVisible(ids:distanceFromBottom:)`` ends the wait for the rows of a
  /// jump at the first report that it accepts.
  ///
  /// - Parameter ids: The identifiers of the items in view.
  /// - Returns: `false` while the manager waits for the rows of a jump and
  ///   `ids` does not include the item of the jump, else `true`.
  private func acceptsReport(of ids: [String]) -> Bool {
    guard let jumpItemID else { return true }
    return ids.contains(jumpItemID)
  }

  /// Sets ``isPinnedToBottom``, and clears the new item count and the kept
  /// anchor on a change to pinned.
  ///
  /// A pinned list follows the bottom, so a kept anchor, such as the item of
  /// an earlier jump, has no use after the list is back at the bottom.
  ///
  /// - Parameter pinned: The new value.
  private func setPinned(_ pinned: Bool) {
    guard pinned != isPinnedToBottom else { return }
    isPinnedToBottom = pinned
    if pinned {
      newItemsSinceUnpinned = 0
      anchorID = nil
    }
  }

  /// Clears the requested scroll and sends it. The scroll moves the list
  /// away from the item of a jump, so it ends the wait for the rows of the
  /// jump.
  private func sendPendingScroll() {
    pendingScroll = nil
    jumpItemID = nil
    onScroll(.bottom)
  }
}
