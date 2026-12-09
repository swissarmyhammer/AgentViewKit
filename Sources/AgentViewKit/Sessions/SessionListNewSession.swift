import EditorCommands

/// The live new session action of one session list.
///
/// The anchor of the scope around the list (``SessionListCommandScope``)
/// writes the action of the view to the target on each update. The command
/// reads the target when it runs.
@MainActor final class SessionListNewSessionTarget {
  /// The new session action of the host, or `nil` when the host gives none.
  var action: (() -> Void)?
}

/// New Session of a session list as an EditorKit command (EditorKit
/// 844842ec, user decision 2026-12-08).
///
/// Command-N is one contextual role, `StandardRole.newItem`. The app
/// registers `file.newItem` once at its window: that command has the key
/// Command-N and the one New row of the File menu, and the title of the row
/// is the title of the command that will run for the focus. The session
/// list binds the role at the scope around the list
/// (``SessionListTrashCommands/segment(for:)``) to `agent.newSession`, with
/// `.offers`. Thus Command-N in the list runs New Session, and the File
/// menu row reads "New Session".
///
/// `agent.newSession` has no key and no menu placement of its own: the key
/// and the File menu row are the ones of `file.newItem`. The palette shows
/// it while it can run. It runs the same action as the New Session button
/// of the list. When the host gives no new session action, the command is
/// unavailable with a reason, and the role falls through to the binding of
/// an enclosing scope, such as the default of the app.
nonisolated enum SessionListNewSession {
  /// The command id: `agent.newSession`.
  static let id = CommandID(AgentCommandVerb.idPrefix + "newSession")

  /// The title that the button, the File menu row and the palette show.
  static var title: String {
    String(localized: "New Session", bundle: .module)
  }

  /// The presentation of the command: the id, the title and the icon. It
  /// has no menu, no context menu and no key.
  static var presentation: AgentCommandPresentation {
    AgentCommandPresentation(id: id, title: title, icon: AgentSymbol.newSession, menu: nil, contextMenu: nil)
  }

  /// Registers `agent.newSession` at `path`, and binds the `std.newItem`
  /// role at `path` to it with `.offers`.
  ///
  /// - Parameters:
  ///   - target: The target of the list.
  ///   - path: The path of the scope around the list.
  ///   - registry: The registry to register into.
  static func register(
    _ target: SessionListNewSessionTarget, at path: FocusPath, into registry: inout CommandRegistry
  ) {
    registry.register(
      CommandDefinition(presentation, target: target) { target, _ in
        SessionListNewSessionCommand(target: target)
      },
      at: path)
    registry.bind(.newItem, to: SessionListNewSessionCommand(target: target), policy: .offers, at: path)
  }

  /// Removes `agent.newSession` and the binding of the `std.newItem` role at
  /// `path`.
  ///
  /// - Parameters:
  ///   - path: The path of the scope around the list.
  ///   - registry: The registry to remove the command from.
  static func deregister(at path: FocusPath, from registry: inout CommandRegistry) {
    registry.unregister(id, at: path)
    registry.unbind(.newItem, at: path)
  }
}

/// The command `agent.newSession`: runs the new session action of the host.
///
/// The command is a value, as EditorKit requires. It holds its target
/// weakly, so a registry that outlives the list does not keep the list.
nonisolated struct SessionListNewSessionCommand: EditorCommands.Command {
  /// The target of the list.
  weak let target: SessionListNewSessionTarget?

  var id: CommandID { SessionListNewSession.id }

  var title: String { SessionListNewSession.title }

  /// Tells if the new session action can run.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: `.sessionListNotShown` with no target,
  ///   `.noNewSessionAction` when the host gives no action, otherwise
  ///   `.available`.
  func availability(in context: CommandContext) -> Availability {
    CommandTargetAccess.availability(at: target, unavailable: .sessionListNotShown) { target in
      target.action == nil ? .noNewSessionAction : .available
    }
  }

  /// Runs the new session action of the host. With no target or no action,
  /// the run declines.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: `true` when the action ran.
  func run(in context: CommandContext) -> Bool {
    CommandTargetAccess.run(at: target) { target in
      guard let action = target.action else { return false }
      action()
      return true
    }
  }
}

/// The reasons of a New Session command that cannot run.
nonisolated extension Availability {
  /// The availability of New Session when its session list is gone.
  static var sessionListNotShown: Availability {
    .unavailable(reason: String(localized: "The session list is not shown.", bundle: .module))
  }

  /// The availability of New Session when the host gives no new session
  /// action.
  static var noNewSessionAction: Availability {
    .unavailable(reason: String(localized: "The host gives no new session action.", bundle: .module))
  }
}
