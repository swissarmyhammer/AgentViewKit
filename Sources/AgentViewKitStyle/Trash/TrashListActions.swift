/// The closures of the caller of a ``TrashList``.
///
/// The store of the caller keeps the state of the Trash, and these closures
/// change it. The list gives the ids of the items in list order, the newest
/// removal first. When a closure throws, the list gives the error to
/// ``onError``, and shows no alert of its own. A cancelled closure
/// (`CancellationError`) is no failure, and goes to no closure. The list does
/// nothing with undo: the store owns it.
public struct TrashListActions {
  /// Puts back the items with the ids.
  public var putBack: @MainActor ([String]) async throws -> Void

  /// Erases each item of the Trash.
  public var emptyTrash: @MainActor () async throws -> Void

  /// Erases the items with the ids.
  public var deleteImmediately: @MainActor ([String]) async throws -> Void

  /// Loads the next page of items. The list calls it when the last row
  /// shows while the store has more items.
  public var loadMore: @MainActor () async throws -> Void

  /// Shows the error of a closure that failed.
  public var onError: @MainActor (any Error) -> Void

  /// Makes the closures of a Trash.
  ///
  /// - Parameters:
  ///   - putBack: Puts back the items with the ids.
  ///   - emptyTrash: Erases each item of the Trash.
  ///   - deleteImmediately: Erases the items with the ids.
  ///   - loadMore: Loads the next page of items. Nothing by default, for a
  ///     store that gives each item at once.
  ///   - onError: Shows the error of a closure that failed.
  public init(
    putBack: @escaping @MainActor ([String]) async throws -> Void,
    emptyTrash: @escaping @MainActor () async throws -> Void,
    deleteImmediately: @escaping @MainActor ([String]) async throws -> Void,
    loadMore: @escaping @MainActor () async throws -> Void = {},
    onError: @escaping @MainActor (any Error) -> Void
  ) {
    self.putBack = putBack
    self.emptyTrash = emptyTrash
    self.deleteImmediately = deleteImmediately
    self.loadMore = loadMore
    self.onError = onError
  }

  /// Runs `call`, and gives its error to ``onError``.
  ///
  /// - Parameter call: A closure of the caller.
  func report(_ call: @MainActor () async throws -> Void) async {
    do {
      try await call()
    } catch is CancellationError {
      return
    } catch {
      onError(error)
    }
  }
}
