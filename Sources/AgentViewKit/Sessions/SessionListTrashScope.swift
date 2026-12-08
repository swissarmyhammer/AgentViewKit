import AgentViewKitStyle
import AppKit
import EditorCommands
import EditorCommandsUI
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The live values of the Trash commands of one session list: Move to Trash
/// and Show Trash (user decision, 2026-12-08).
///
/// The anchor of the scope (``SessionListTrashScope``) writes the values of
/// the view to the target on each update. The commands read the target when
/// they run.
@MainActor final class SessionListTrashTarget {
  /// A call of the model that a command starts.
  typealias Call = @MainActor () async throws -> Void

  /// The connection model of the list, or `nil` before the mount gives it.
  var connection: ConnectionModel?

  /// Starts the call of the model for the session with the id. The session
  /// list reports the press, runs the call in a task, and shows its error.
  var start: (SessionId, @escaping Call) -> Void = { _, _ in }

  /// Shows the Trash of the host, or `nil` when the host shows no Trash.
  var showTrash: (() -> Void)?

  /// Tells the host that a session went to the Trash, or `nil`.
  var onMoved: ((SessionId) -> Void)?

  /// Gives the first responder of the window of the list, or `nil`. While it
  /// is a text input that edits, Move to Trash does not run, so Delete and
  /// Command-Delete keep their text meaning.
  var firstResponder: () -> NSResponder? = { nil }

  /// Moves the session with the id to the Trash: starts
  /// `ConnectionModel.trashSession(_:)`.
  ///
  /// - Parameter id: The id of the session.
  func moveToTrash(_ id: SessionId) {
    guard let connection else { return }
    start(id, Self.trashCall(of: id, in: connection, onMoved: onMoved))
  }

  /// The call that moves a session to the Trash, for the commands and for
  /// the Move to Trash button of a row.
  ///
  /// - Parameters:
  ///   - id: The id of the session.
  ///   - connection: The connection model.
  ///   - onMoved: Tells the host that the session went to the Trash, or
  ///     `nil`.
  /// - Returns: The call: `ConnectionModel.trashSession(_:)`, and then
  ///   `onMoved` with the id. When the trash fails, the call throws and does
  ///   not call `onMoved`.
  static func trashCall(
    of id: SessionId, in connection: ConnectionModel, onMoved: ((SessionId) -> Void)?
  ) -> Call {
    {
      try await connection.trashSession(id)
      onMoved?(id)
    }
  }
}

/// The Trash commands of a session list, at the path of the scope around the
/// list (``SessionListTrashCommands/segment(for:)``).
///
/// Move to Trash and Show Trash are the shared commands of
/// `AgentViewKitStyle` (`TrashCommands`). The scope is a scope of its own
/// around the scope of the rows, because the row list registers its own
/// commands at the path of its scope, and only the newest registration at a
/// path is active. A command of an ancestor scope runs at each scope below
/// it, so Command-Delete on a row runs Move to Trash with the path of the row.
enum SessionListTrashCommands {
  /// The segment kind of the scope around the session list.
  static let segmentKind = "sessionListTrash"

  /// The noun of Move to Trash in the command palette: "Move Session to
  /// Trash".
  static var noun: String {
    String(localized: "Session", bundle: .module, comment: "The noun of Move Session to Trash.")
  }

  /// The segment of the scope around the session list of a connection model.
  ///
  /// - Parameter connection: The connection model of the list.
  /// - Returns: The segment `sessionListTrash:<id>`, with the identity of the
  ///   connection model as its id, as ``SessionListView/listSegment(for:)``.
  static func segment(for connection: ConnectionModel) -> FocusSegment {
    FocusSegment(kind: segmentKind, id: String(UInt(bitPattern: ObjectIdentifier(connection))))
  }

  /// The id of the session of the row on `path`.
  ///
  /// - Parameter path: The invocation path of a command.
  /// - Returns: The id of the last session row segment of the path, or `nil`
  ///   when the path is not in a session row.
  static func sessionID(on path: FocusPath) -> SessionId? {
    guard let segment = path.segments.last(where: { $0.kind == SessionListView.rowKind }), let id = segment.id
    else { return nil }
    return SessionId(rawValue: id)
  }

  /// Registers the Trash commands of the target at `path`.
  ///
  /// Move to Trash registers only when the agent serves the session Trash.
  /// It is available on a session row. Show Trash registers only when the
  /// agent serves the session Trash and the host shows a Trash. The call
  /// removes a command that an earlier call registered and that this call
  /// does not register.
  ///
  /// - Parameters:
  ///   - target: The target of the list.
  ///   - canTrash: Whether the agent serves the session Trash.
  ///   - path: The path of the scope around the list.
  ///   - registry: The registry to register into.
  static func register(
    _ target: SessionListTrashTarget, canTrash: Bool, at path: FocusPath, into registry: inout CommandRegistry
  ) {
    registry.tree = registry.tree.merging(nil, by: .host, at: path)
    guard canTrash else {
      unregisterCommands(at: path, from: &registry)
      return
    }
    TrashCommands.registerMoveToTrash(
      noun: noun, at: path, into: &registry,
      isAvailable: { sessionID(on: $0.context.path) != nil },
      firstResponder: { [weak target] in target?.firstResponder() }
    ) { [weak target] invocation in
      guard let target, let id = sessionID(on: invocation.context.path) else { return }
      target.moveToTrash(id)
    }
    guard target.showTrash != nil else {
      registry.unregister(TrashCommandVerb.showTrash.id, at: path)
      return
    }
    TrashCommands.registerShowTrash(at: path, into: &registry) { [weak target] in
      target?.showTrash?()
    }
  }

  /// Removes each Trash command at `path`, and the `.host` part of the node
  /// that ``register(_:canTrash:at:into:)`` wrote.
  ///
  /// - Parameters:
  ///   - path: The path of the scope around the list.
  ///   - registry: The registry to remove the commands from.
  static func deregister(at path: FocusPath, from registry: inout CommandRegistry) {
    unregisterCommands(at: path, from: &registry)
    registry.tree = registry.tree.removing(.host, at: path)
  }

  /// Removes Move to Trash, with each of its keys, and Show Trash at `path`.
  ///
  /// - Parameters:
  ///   - path: The path of the scope around the list.
  ///   - registry: The registry to remove the commands from.
  private static func unregisterCommands(at path: FocusPath, from registry: inout CommandRegistry) {
    registry.unregister(TrashCommandVerb.moveToTrash.id, at: path)
    registry.unregister(TrashCommandVerb.showTrash.id, at: path)
  }
}

/// The scope around a session list, with its Trash commands.
///
/// The modifier adds the segment ``SessionListTrashCommands/segment(for:)``
/// to the path of the enclosing scope, or starts a root path when there is
/// none, and registers the Trash commands at that path. When no ancestor
/// installs a system with `.commandSystem(_:)`, the scope uses a private
/// system, as the row list does.
struct SessionListTrashScope: ViewModifier {
  /// The connection model of the list.
  let connection: ConnectionModel

  /// Starts a call of the model for the session with the id
  /// (``SessionListTrashTarget/start``).
  let start: (SessionId, @escaping SessionListTrashTarget.Call) -> Void

  /// Shows the Trash of the host, or `nil`.
  let showTrash: (() -> Void)?

  /// Tells the host that a session went to the Trash, or `nil`.
  let onMoved: ((SessionId) -> Void)?

  @Environment(\.commandSystem) private var ambientSystem
  @Environment(\.commandScopePath) private var parentPath

  /// The target of the commands.
  @State private var target = SessionListTrashTarget()

  /// The system that the scope uses when no ancestor installs one.
  @State private var standaloneSystem = CommandSystem()

  func body(content: Self.Content) -> some View {
    let segment = SessionListTrashCommands.segment(for: connection)
    let system = ambientSystem ?? standaloneSystem
    let canTrash = connection.canTrashSessions
    content
      .background(
        AgentScopeAnchor(
          target: target, system: system, path: parentPath?.appending(segment) ?? .root(segment),
          unregister: SessionListTrashCommands.deregister(at:from:),
          write: { [connection, start, showTrash, onMoved] target, anchor in
            target.connection = connection
            target.start = start
            target.showTrash = showTrash
            target.onMoved = onMoved
            target.firstResponder = { [weak anchor] in anchor?.window?.firstResponder }
          },
          register: { target, path, registry in
            SessionListTrashCommands.register(target, canTrash: canTrash, at: path, into: &registry)
          })
      )
      .commandScope(segment: segment)
      .commandSystem(system)
  }
}
