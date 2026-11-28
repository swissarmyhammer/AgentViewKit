import Testing

@testable import AgentViewKit

/// The scroll of the kit that did not end in a ``ConversationView``
/// (``ConversationScrollSettle``): a scroll to the bottom, a scroll to an
/// item, or none. One value holds the scroll, so the list cannot keep the
/// rows at the bottom and wait for the row of an item at the same time.
@Suite struct ConversationScrollSettleTests {
  /// A production change that fails this test: the list starts with no
  /// scroll to the bottom, so the virtual stack does not mount the rows at
  /// the bottom in the first pass.
  @Test func theListStartsWithAScrollToTheBottom() {
    #expect(ConversationScrollSettle.initial == .bottom)
    #expect(ConversationScrollSettle.initial.keepsBottomRows)
    #expect(ConversationScrollSettle.initial.itemID == nil)
  }

  /// A production change that fails this test: a scroll to an item keeps
  /// the rows at the bottom mounted, or gives no row key to wait for.
  @Test func aScrollToAnItemWaitsForItsRowAndNotForTheBottomRows() {
    let settle = ConversationScrollSettle.item("row")

    #expect(settle.itemID == "row")
    #expect(!settle.keepsBottomRows)
  }

  /// A production change that fails this test: a move of the list away
  /// from the bottom ends a scroll to an item, so the list does not scroll
  /// to the row again when the row comes into view.
  @Test func aMoveAwayFromTheBottomKeepsTheScrollToAnItem() {
    var settle = ConversationScrollSettle.item("row")

    settle.leaveBottom()

    #expect(settle == .item("row"))
  }

  /// A production change that fails this test: a move of the list away
  /// from the bottom does not end the scroll to the bottom, so the stack
  /// keeps the rows at the bottom mounted.
  @Test func aMoveAwayFromTheBottomEndsTheScrollToTheBottom() {
    var settle = ConversationScrollSettle.bottom

    settle.leaveBottom()

    #expect(settle == .none)
    #expect(!settle.keepsBottomRows)
  }

  /// A production change that fails this test: the second scroll to the
  /// row of an item does not end the scroll, so each later report of the
  /// row scrolls to it again.
  @Test func theRowOfAnItemInViewEndsTheScrollToTheItem() {
    var settle = ConversationScrollSettle.item("row")

    let id = settle.settleItem(visible: ["other", "row"])

    #expect(id == "row")
    #expect(settle == .none)
  }

  /// A production change that fails this test: a report without the row of
  /// the item ends the scroll to the item before the row is in view.
  @Test func aReportWithoutTheRowKeepsTheScrollToTheItem() {
    var settle = ConversationScrollSettle.item("row")

    let id = settle.settleItem(visible: ["other"])

    #expect(id == nil)
    #expect(settle == .item("row"))
  }

  /// A production change that fails this test: a report of rows in view
  /// ends a scroll to the bottom as if it were a scroll to an item.
  @Test func aReportDoesNotEndTheScrollToTheBottom() {
    var settle = ConversationScrollSettle.bottom

    let id = settle.settleItem(visible: ["row"])

    #expect(id == nil)
    #expect(settle == .bottom)
  }
}
