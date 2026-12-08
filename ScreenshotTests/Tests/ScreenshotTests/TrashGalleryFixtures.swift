import AgentViewKit
import EditorCommands
import EditorCommandsUI
import EditorSwiftUI
import SwiftUI

/// The Trash for the review gallery: three removed tasks, newest first, with
/// one selected row, and the empty Trash.
@MainActor
enum TrashGalleryFixtures {
  /// One removed task.
  struct Item: TrashListItem {
    /// The id of the task.
    let id: String
    /// The title of the task.
    let title: String
    /// The column the task came from.
    let detail: String
    /// The time of the removal.
    let removedAt: Date
    /// Who removed the task.
    let removedBy: String?
    /// The symbol of a task.
    var symbol: EditorSymbol { .status(.pending) }
    /// The accessibility identifier of the row.
    var accessibilityIdentifier: String { "gallery-trash-\(id)" }
  }

  /// The time that the removals count back from.
  static let removalTime = Date(timeIntervalSinceReferenceDate: 800_000_000)

  /// The step between two removals, in seconds.
  static let step: TimeInterval = 3_600

  /// The removed tasks.
  static let items = [
    Item(id: "1", title: "Fix the build", detail: "From: Doing", removedAt: removalTime, removedBy: "Alice"),
    Item(
      id: "2", title: "Write the release notes", detail: "From: To Do", removedAt: removalTime - step, removedBy: nil),
    Item(
      id: "3", title: "Review the diff of the status line", detail: "From: Review", removedAt: removalTime - 2 * step,
      removedBy: "Bob"),
  ]

  /// The closures of the gallery, which do nothing.
  static let actions = TrashListActions(
    putBack: { _ in }, emptyTrash: {}, deleteImmediately: { _ in }, onError: { _ in })

  /// The Trash with one selected row.
  static var gallery: some View {
    TrashList(items: items, selection: .constant(["2"]), actions: actions)
      .trashListReferenceDate(removalTime)
      .commandScope(segment: FocusSegment(kind: "galleryTrash"))
      .scrollContentMargins(\.tile.margin)
  }

  /// The empty Trash.
  static var empty: some View {
    TrashList(items: [Item](), selection: .constant([]), actions: actions)
      .commandScope(segment: FocusSegment(kind: "galleryEmptyTrash"))
  }

  /// The height of each image, in points.
  nonisolated static let height: CGFloat = 280

  /// The size of each image.
  nonisolated static let size = CGSize(width: SnapshotFixtures.narrowWidth, height: height)
}
