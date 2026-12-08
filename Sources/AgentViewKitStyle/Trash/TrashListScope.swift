import EditorCommands

/// The focus segments and the accessibility identifiers of a ``TrashList``.
///
/// The list registers its commands at the command scope path of its caller.
/// It puts its rows in a scope of its own, ``listSegment``, below that path,
/// and each row adds its own segment (``rowSegment(for:)``). So a jump session
/// labels the rows, the `nav.*` commands of the host move between them, and a
/// command of a list of the caller, such as Move to Trash, knows that the
/// focus is in a Trash (``contains(_:)``).
public nonisolated enum TrashListScope {
  /// The segment kind of the scope of a row.
  public static let rowKind = "trashItem"

  /// The segment of the scope that holds the rows of a list.
  public static let listSegment = FocusSegment(kind: "trashList")

  /// The accessibility identifier of the empty state.
  public static let emptyIdentifier = "trash-list-empty"

  /// The accessibility identifier of the progress row of the next page.
  public static let loadMoreIdentifier = "trash-list-load-more"

  /// The segment of the scope of the row of an item.
  ///
  /// - Parameter id: The id of the item.
  /// - Returns: The segment `trashItem:<id>`.
  public static func rowSegment(for id: String) -> FocusSegment {
    FocusSegment(kind: rowKind, id: id)
  }

  /// The path of the scope of the row of an item.
  ///
  /// - Parameters:
  ///   - id: The id of the item.
  ///   - callerPath: The command scope path of the caller of the list.
  /// - Returns: The path `<callerPath>/trashList/trashItem:<id>`.
  public static func rowPath(for id: String, under callerPath: FocusPath) -> FocusPath {
    callerPath.appending(listSegment).appending(rowSegment(for: id))
  }

  /// Tells if `path` is in a Trash: in the scope of the rows of a list.
  ///
  /// - Parameter path: A path, such as the invocation path of a command.
  /// - Returns: `true` when a segment of `path` is ``listSegment``.
  public static func contains(_ path: FocusPath) -> Bool {
    path.segments.contains(listSegment)
  }

  /// The id of the item of the row whose scope is `path`, when that row is a
  /// row of the list of the caller at `callerPath`.
  ///
  /// - Parameters:
  ///   - path: A focused path, or `nil`.
  ///   - callerPath: The command scope path of the caller of the list.
  /// - Returns: The id, or `nil` when `path` is not the path of a row of the
  ///   list.
  static func rowID(on path: FocusPath?, under callerPath: FocusPath) -> String? {
    guard let path, let segment = path.segments.last, segment.kind == rowKind, let id = segment.id,
      path == rowPath(for: id, under: callerPath)
    else { return nil }
    return id
  }
}
