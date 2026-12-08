import EditorCommands

/// The default keys of the trash commands, as Finder and Mail bind them.
///
/// These chords move to EditorKit's `StandardChords` under these names:
/// `moveToTrash`, `putBack`, `deleteImmediately` and `emptyTrash` (the
/// KanbanViewKit request to EditorKit, in the coordinator message of
/// 2026-12-07). The pinned EditorKit does not have them yet, so this type is
/// the one place that spells them. When `StandardChords` has them, delete
/// this type and read `StandardChords`.
///
/// Each chord is the canonical EditorKit spelling, with the modifier glyphs
/// in the `⌃⌥⇧⌘` order.
nonisolated enum TrashChords {
  /// Command-Delete.
  private static let commandDelete = KeyChord("⌘" + KeyChord.delete.rawValue)

  /// Move to Trash: Command-Delete, and Delete in a list scope.
  static let moveToTrash: [KeyChord] = [commandDelete, .delete]

  /// Put Back: Command-Delete, in the Trash.
  static let putBack = commandDelete

  /// Delete Immediately: Option-Command-Delete.
  static let deleteImmediately = KeyChord("⌥⌘" + KeyChord.delete.rawValue)

  /// Empty Trash: Shift-Command-Delete, and Option-Shift-Command-Delete,
  /// which empties the Trash with no alert, as in Finder.
  static let emptyTrash: [KeyChord] = [
    KeyChord("⇧⌘" + KeyChord.delete.rawValue), KeyChord("⌥⇧⌘" + KeyChord.delete.rawValue),
  ]
}
