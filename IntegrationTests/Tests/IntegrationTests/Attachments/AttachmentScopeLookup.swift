import EditorCommands
import EditorCommandsUI

@testable import AgentViewKit

/// The lookups that the hosted attachment tests share at the scope of an
/// attachment: its path, and the ids of its context menu. The scope path and
/// the policy of the unavailable rows are in one place.
@MainActor enum AttachmentScopeLookup {
  /// The path of the scope of the attachment of `id`, at the root of the
  /// window.
  ///
  /// - Parameter id: The id of the attachment of the scope.
  /// - Returns: The path `agentAttachment:<id>`.
  static func scopePath(of id: AttachmentID) -> FocusPath {
    FocusPath.root(AgentScopeKind.attachment(id))
  }

  /// The ids of the context menu of the scope of the attachment of `id`.
  ///
  /// - Parameters:
  ///   - system: The command system of the mounted view.
  ///   - id: The id of the attachment of the scope.
  /// - Returns: The ids of the context menu at ``scopePath(of:)``, with each
  ///   unavailable row (`.disable`), so a row that is placed shows.
  static func contextMenuIDs(in system: CommandSystem, at id: AttachmentID) -> [CommandID] {
    system.registry.contextMenuMirror(at: scopePath(of: id), unavailable: .disable).map(\.id)
  }
}
