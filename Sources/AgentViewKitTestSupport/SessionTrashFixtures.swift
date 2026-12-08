import AgentViewKitDemoSupport
import Foundation
import FoundationModelsACP

/// The wire texts of a scripted agent that serves the session Trash of SAH
/// (`_sah/session/trash`, `_sah/session/putBack`,
/// `_sah/session/emptyTrash`).
///
/// A test gives these texts to a ``ScriptedSession`` in its `configure`
/// closure. The connection model sends `session/list` for the session list
/// and for the Trash list. After each Trash call, it loads the session list
/// first and then the Trash list, so a test queues the `session/list`
/// results in that order.
public enum SessionTrashFixtures {
  /// The `initialize` result of an agent that serves the session Trash:
  /// protocol version 2 with the session capabilities, and
  /// `_meta.sah.trash = true`.
  public static let initializeResult = #"""
    {"info": \#(ScriptedSession.agentInfo), "protocolVersion": 2, "capabilities": {"session": {}},
     "_meta": {"sah": {"version": \#(SAH.version), "graphql": [], "trash": true}}}
    """#

  /// The JSON text of one live session of a `session/list` result.
  ///
  /// - Parameters:
  ///   - id: The id of the session.
  ///   - title: The title of the session.
  /// - Returns: The JSON object of the session, in the working directory
  ///   of ``ScriptedSession``.
  public static func session(_ id: String, title: String) -> String {
    #"{"sessionId": "\#(id)", "cwd": "\#(ScriptedSession.workingDirectory)", "title": "\#(title)"}"#
  }

  /// The JSON text of one trashed session of a `session/list` result, with
  /// its trash time in `_meta.sah.trashed.at`.
  ///
  /// - Parameters:
  ///   - id: The id of the session.
  ///   - title: The title of the session.
  ///   - trashedAt: The ISO 8601 time of the move to the Trash.
  /// - Returns: The JSON object of the session.
  public static func trashedSession(_ id: String, title: String, trashedAt: String) -> String {
    #"""
    {"sessionId": "\#(id)", "cwd": "\#(ScriptedSession.workingDirectory)", "title": "\#(title)",
     "_meta": {"sah": {"trashed": {"at": "\#(trashedAt)"}}}}
    """#
  }

  /// A `session/list` result with one page.
  ///
  /// - Parameter sessions: The JSON objects of the sessions.
  /// - Returns: The JSON text of the result, with no next cursor.
  public static func page(_ sessions: [String]) -> String {
    #"{"sessions": [\#(sessions.joined(separator: ", "))]}"#
  }
}
