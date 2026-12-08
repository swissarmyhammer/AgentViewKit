import EditorSwiftUI
import Foundation

/// One item of a ``TrashList``: a session, a task, a skill or another item
/// that the user moved to the Trash.
///
/// The store of the caller keeps the items. A conforming type gives the
/// values that a row shows, and a stable `String` id, which the selection and
/// the closures of the list give back. An item is a value that the commands
/// of the list read on the main actor, so it is `Sendable`.
public nonisolated protocol TrashListItem: Identifiable, Sendable where ID == String {
  /// The title of the item, such as the title of a task.
  var title: String { get }

  /// The detail line of the item, such as "From: Doing", or an empty text
  /// for none.
  var detail: String { get }

  /// The time when the user moved the item to the Trash.
  var removedAt: Date { get }

  /// The name of who moved the item to the Trash, or `nil` when the store
  /// does not know it.
  var removedBy: String? { get }

  /// The symbol of the item. Each symbol that the view kits share is an
  /// EditorKit `EditorSymbol`.
  var symbol: EditorSymbol { get }

  /// The accessibility identifier of the row of the item.
  var accessibilityIdentifier: String { get }
}

nonisolated extension Sequence where Element: TrashListItem {
  /// The items in the order of a ``TrashList``: the newest removal first.
  /// Two items with the same time stand in the order of their ids, so the
  /// order is stable.
  var newestFirst: [Element] {
    sorted { ($0.removedAt, $1.id) > ($1.removedAt, $0.id) }
  }
}
