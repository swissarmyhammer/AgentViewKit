import EditorCommands
import EditorCommandsUI
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The scope around a session list, with its Trash commands
/// (``SessionListTrashCommands``) and its New Session command
/// (``SessionListNewSession``).
///
/// The modifier adds the segment ``SessionListTrashCommands/segment(for:)``
/// to the path of the enclosing scope, or starts a root path when there is
/// none, and registers the commands at that path. The keys of the commands
/// need the command system of the host (`.commandSystem(_:)`) and the key
/// router of EditorKit (`.commandKeyRouting()`) at the root of the window.
/// When no ancestor installs a system, the scope uses a private system, as
/// the row list does. No key router and no menu reads that system, so in
/// such a host the commands of the scope have no key and no menu item.
struct SessionListCommandScope: ViewModifier {
  /// The connection model of the list.
  let connection: ConnectionModel

  /// Starts a call of the model for the session with the id
  /// (``SessionListTrashTarget/start``).
  let start: (SessionId, @escaping SessionListTrashTarget.Call) -> Void

  /// Shows the Trash of the host, or `nil`.
  let showTrash: (() -> Void)?

  /// Tells the host that a session went to the Trash, or `nil`.
  let onMoved: ((SessionId) -> Void)?

  /// The new session action of the host, or `nil`.
  let newSession: (() -> Void)?

  @Environment(\.commandSystem) private var ambientSystem
  @Environment(\.commandScopePath) private var parentPath

  /// The target of the Trash commands.
  @State private var target = SessionListTrashTarget()

  /// The target of New Session.
  @State private var newSessionTarget = SessionListNewSessionTarget()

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
          unregister: Self.deregister(at:from:),
          write: { [connection, start, showTrash, onMoved, newSession, newSessionTarget] target, _ in
            target.connection = connection
            target.start = start
            target.showTrash = showTrash
            target.onMoved = onMoved
            newSessionTarget.action = newSession
          },
          register: { [newSessionTarget] target, path, registry in
            SessionListTrashCommands.register(target, canTrash: canTrash, at: path, into: &registry)
            SessionListNewSession.register(newSessionTarget, at: path, into: &registry)
          })
      )
      .commandScope(segment: segment)
      .commandSystem(system)
  }

  /// Removes each command of the scope at `path`.
  ///
  /// - Parameters:
  ///   - path: The path of the scope around the list.
  ///   - registry: The registry to remove the commands from.
  private static func deregister(at path: FocusPath, from registry: inout CommandRegistry) {
    SessionListNewSession.deregister(at: path, from: &registry)
    SessionListTrashCommands.deregister(at: path, from: &registry)
  }
}
