import Foundation

/// The alert of a Trash before it erases items: Empty Trash and Delete
/// Immediately.
///
/// This is the one localized copy of the alert text of the view kits. The
/// text is the text of Finder (the `en.lproj` string table of Finder on macOS
/// 27): the alert of Empty Trash, and the alert of Delete Immediately for one
/// item and for more than one item. The alert has two buttons: Cancel, the
/// default button, and the button of ``confirmTitle``, which is destructive.
public struct TrashConfirmation: Hashable, Sendable {
  /// What the Trash does when the user confirms.
  public enum Action: Hashable, Sendable {
    /// Erase each item of the Trash.
    case emptyTrash

    /// Erase the items with these ids, in list order.
    case deleteImmediately(ids: [String])
  }

  /// What the Trash does when the user confirms.
  public let action: Action

  /// The title of the alert: the question.
  public let title: String

  /// The message of the alert, under the title.
  public let message: String

  /// The title of the destructive button.
  public let confirmTitle: String

  /// The title of the button that cancels: the default button of the alert.
  public static var cancelTitle: String {
    String(localized: "Cancel", bundle: .module)
  }

  /// The alert of Empty Trash.
  public static var emptyTrash: TrashConfirmation {
    TrashConfirmation(
      action: .emptyTrash,
      title: String(localized: "Are you sure you want to permanently erase the items in the Trash?", bundle: .module),
      message: undoWarning,
      confirmTitle: String(localized: "Empty Trash", bundle: .module))
  }

  /// The alert of Delete Immediately for `items`.
  ///
  /// One item: the title names the item. More than one item: the title and
  /// the message count the items.
  ///
  /// - Parameter items: The selected items, in list order.
  /// - Returns: The alert, whose action erases the items.
  public static func deleteImmediately<Item: TrashListItem>(_ items: [Item]) -> TrashConfirmation {
    TrashConfirmation(
      action: .deleteImmediately(ids: items.map(\.id)), title: deleteTitle(of: items),
      message: deleteMessage(count: items.count), confirmTitle: String(localized: "Delete", bundle: .module))
  }

  /// The warning at the end of each alert.
  private static var undoWarning: String {
    String(localized: "You can’t undo this action.", bundle: .module)
  }

  /// The title of the alert of Delete Immediately.
  ///
  /// - Parameter items: The selected items.
  /// - Returns: The question for one named item, or for a count of items.
  private static func deleteTitle<Item: TrashListItem>(of items: [Item]) -> String {
    guard items.count > 1 else {
      let title = items.first?.title ?? ""
      return String(
        localized: "trash.delete-one.title", defaultValue: "Are you sure you want to delete “\(title)”?",
        bundle: .module, comment: "The title of the alert of Delete Immediately for one item, with its title.")
    }
    return String(
      localized: "trash.delete-many.title",
      defaultValue: "Are you sure you want to delete the \(items.count) selected items?", bundle: .module,
      comment: "The title of the alert of Delete Immediately for more than one item.")
  }

  /// The message of the alert of Delete Immediately.
  ///
  /// - Parameter count: The number of selected items.
  /// - Returns: The message for one item, or for a count of items.
  private static func deleteMessage(count: Int) -> String {
    guard count > 1 else {
      return String(
        localized: "This item will be deleted immediately. You can’t undo this action.", bundle: .module)
    }
    return String(
      localized: "trash.delete-many.message",
      defaultValue: "\(count) items will be deleted immediately. You can’t undo this action.", bundle: .module,
      comment: "The message of the alert of Delete Immediately for more than one item.")
  }
}
