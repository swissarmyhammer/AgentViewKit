import AgentViewKitStyle
import EditorCommands
import EditorCommandsUI
import SwiftUI

/// The agent command scope of a connection: the parent scope of the request
/// cards of a connection while no session scope is in the window.
///
/// The scope adds the segment `agentConnection:<id>` to the focus path. It
/// gives the views in it the command system of the agent scopes and the
/// segment of the nearest agent command scope. Thus a ``RequestDeck`` in it
/// adds the scope of the deck, and each card of the deck adds its own scope
/// (`agentRequest:<id>`, `agentElicitation:<id>`), where the card binds Esc
/// (Cancel) and Return (Submit Answer).
///
/// The scope registers no command. It has no subject, so no verb of a
/// session, such as Stop or Send Message, shows in the menus.
///
/// In an agent command scope, such as the scope of a session, the modifier
/// does not change the view: the cards use the enclosing scope as their
/// parent. Thus a connection scope and a session scope never mount the same
/// path, and the cards of a session deck keep their paths.
///
/// When no ancestor installs a system with `.commandSystem(_:)`, the scope
/// uses a private system, and installs it for the views in the scope, as
/// ``AgentCommandScope`` does.
struct AgentConnectionScope: ViewModifier {
  /// The id of the connection that the host gives.
  let id: String

  @Environment(\.commandSystem) private var ambientSystem

  /// The segment of the nearest enclosing agent command scope, or `nil` out
  /// of one.
  @Environment(\.agentCommandScopeSegment) private var enclosingSegment

  /// The system that the scope uses when no ancestor installs one.
  @State private var standaloneSystem = CommandSystem()

  func body(content: Content) -> some View {
    if enclosingSegment != nil {
      // An agent command scope encloses this scope, so the cards already
      // have their parent there. A second scope would give them another
      // path.
      content
    } else {
      let segment = AgentScopeKind.connection(id)
      let system = ambientSystem ?? standaloneSystem
      content
        .environment(\.agentCommandScopeSegment, segment)
        .environment(\.agentCommandSystem, system)
        .commandScope(segment: segment)
        .commandSystem(system)
    }
  }
}

extension View {
  /// Puts this view in the agent command scope of a connection, so that the
  /// request cards in it bind their keys while no session scope is in the
  /// window.
  ///
  /// Apply the scope to a view that holds ``RequestDeck/init(connection:)``,
  /// for example the detail column while the user signs in and no session
  /// shows. Each card of the deck then gets its own scope, where Esc is
  /// Cancel (`edit.cancel`) and Return is Submit Answer
  /// (`agent.submitElicitation`) of a complete form. The window also needs
  /// the key router (`.commandKeyRouting()`).
  ///
  /// The scope adds the segment `agentConnection:<id>`. It registers no
  /// command: the verbs of a session come only from
  /// ``SwiftUI/View/agentCommandScope(session:)``. In an agent command scope,
  /// such as the scope of a session, this modifier does nothing.
  ///
  /// Use one connection scope for each id in a window. Do not put two
  /// connection scopes with the same id side by side: their cards then have
  /// the same paths. While a session shows, use the session scope in place
  /// of the connection scope:
  ///
  /// ```swift
  /// if let session {
  ///   content.agentCommandScope(session: session)
  /// } else {
  ///   content.agentCommandScope(connection: "<id>")
  /// }
  /// ```
  ///
  /// Do not put a session scope in a connection scope. The path of a session
  /// scope must start at the root (`agentThread:<sessionId>`), as
  /// `AgentCommandTarget.requestPath(in:request:)` tells. In a connection
  /// scope, the path of a session scope starts at
  /// `agentConnection:<id>/agentThread:<sessionId>`, so the cards of the
  /// session deck get other paths. An ``AgentThreadView`` applies a session
  /// scope itself, so do not put a thread view in a connection scope too.
  ///
  /// - Parameter id: A stable id of the connection, unique in the window,
  ///   such as the name of the agent.
  /// - Returns: A view in the scope of the connection.
  public func agentCommandScope(connection id: String) -> some View {
    modifier(AgentConnectionScope(id: id))
  }
}
