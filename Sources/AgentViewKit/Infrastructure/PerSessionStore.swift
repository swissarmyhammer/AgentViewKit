import FoundationModelsACP

/// One object for each session that a view showed, made at the first
/// request for that session.
///
/// A view that shows one session at a time, and can change to another
/// session, keeps the state of each session in this store. A return to a
/// session thus gets its old object again, and a new session gets a new
/// object. ``AgentThreadView`` keeps the scroll position of each session
/// in a store of ``ScrollAnchorManager``, and ``ConversationView`` keeps
/// its own expanded blocks of each session in a store of
/// ``ExpandedBlocksStore``.
///
/// A view reads the store in its body. The dictionary is not observed, so
/// a new object invalidates no view.
@MainActor
final class PerSessionStore<Value: AnyObject> {
  /// Makes the object of a new session.
  private let make: @MainActor () -> Value

  /// The object of each session id.
  private var values: [SessionId: Value] = [:]

  /// Makes an empty store.
  ///
  /// - Parameter make: Makes the object of a new session.
  init(make: @escaping @MainActor () -> Value) {
    self.make = make
  }

  /// The object of a session, made at the first request.
  ///
  /// - Parameter id: The id of the session.
  /// - Returns: The object.
  func value(for id: SessionId) -> Value {
    if let existing = values[id] { return existing }
    let made = make()
    values[id] = made
    return made
  }
}
