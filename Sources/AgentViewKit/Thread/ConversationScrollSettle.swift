/// The scroll of the kit that did not end in a ``ConversationView``: a
/// scroll to the bottom, a scroll to an item, or none.
///
/// One value holds the scroll, so the list cannot keep the rows at the
/// bottom and wait for the row of an item at the same time.
///
/// - A scroll to the bottom keeps the rows at the bottom mounted
///   (``TranscriptRowStack``), so the list shows them in the pass of the
///   scroll. A scroll of the user, a scroll to an item, and a move of the
///   list away from the bottom end it.
/// - A scroll to an item far from the rows that the stack laid out places
///   the row from the estimated heights of the rows before it. The estimate
///   can be wrong by tens of points, and the row then stops under the top
///   bar of the thread (^zg9tysk). The first report that holds the row comes
///   after the stack laid the row out, so the list scrolls to the row again
///   then (``settleItem(visible:)``). A scroll of the user and a scroll to
///   the bottom end it.
nonisolated enum ConversationScrollSettle: Equatable, Sendable {
  /// No scroll of the kit waits.
  case none

  /// A scroll to the bottom did not end.
  case bottom

  /// A scroll to the item of a row key did not end: the list did not yet
  /// report its row in view.
  case item(String)

  /// The scroll when the list starts: the list starts at the bottom.
  static let initial = ConversationScrollSettle.bottom

  /// Whether the stack keeps the rows at the bottom mounted.
  var keepsBottomRows: Bool {
    self == .bottom
  }

  /// The row key of the item of a scroll to an item, or `nil`.
  var itemID: String? {
    guard case .item(let id) = self else { return nil }
    return id
  }

  /// Ends a scroll to the bottom when the list moves away from the bottom.
  /// A scroll to an item stays.
  mutating func leaveBottom() {
    if self == .bottom {
      self = .none
    }
  }

  /// Ends a scroll to an item when `ids` holds its row.
  ///
  /// - Parameter ids: The identifiers of the rows in view, in any order.
  /// - Returns: The row key of the item, when the scroll ended, so the list
  ///   scrolls to the row again. Otherwise `nil`.
  mutating func settleItem(visible ids: [String]) -> String? {
    guard let id = itemID, ids.contains(id) else { return nil }
    self = .none
    return id
  }
}
