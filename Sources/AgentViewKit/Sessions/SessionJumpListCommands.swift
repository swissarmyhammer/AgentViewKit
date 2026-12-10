import EditorCommands
import EditorCommandsUI
import EditorSwiftUI
import FoundationModelsACP
import FoundationModelsACPClient

// The commands of the Jump to Session list (cards ^a5z7k8t and ^rzf0y6k).
// The list registers them at its own scope (``SessionJumpList/segment``):
//
// - Go to Session (`agent.jumpToSession`): shows a session of the list. A
//   payload that names a session of the list (`AgentCommandPayload.session`)
//   shows that session, as a row runs it. With no payload, the command shows
//   the selected row when the list shows it, else the first shown row
//   (``SessionJumpList/returnChoice(selection:shown:)``). It is available
//   while it has a session to show. It is the default action of the list
//   (`StandardRole.defaultAction`) with `takesReturnInFields`, so Return and
//   Command-Return in the filter field run it, and the field only keeps its
//   text on a commit.
// - Close Jump List (`edit.cancel`): runs the close action of the host, such
//   as the end of the sheet of a thread. Esc runs it. It is available while
//   the host gives a close action. While an edit of the filter field is in
//   progress, the first Esc is Cancel Edit of the field.
//
// The list also registers the `nav.*` commands of EditorKit at its scope,
// with the list as their layer, as ``AgentRowList`` does. The sheet of the
// list is a window of its own, and no host registers `nav.*` there. Cancel
// Edit of the filter field runs `nav.drillOut` at the scope of the field:
// with no `nav.drillOut`, the field keeps the focus and its edit, and each
// Esc is Cancel Edit again, so Close Jump List never gets Esc. With the
// drill-out, the first Esc moves the focus from the field to the list, and
// the next Esc is Close Jump List. The arrow keys also move the focus from
// row to row (EditorKit `EditorSelectionList` reads no key itself). The
// `nav.*` commands register after Close Jump List and Go to Session: the
// first available binding of a key at a path wins, so Esc and Return at the
// list stay with the commands of the list.
//
// One mount registers all the commands (``SessionJumpListCommands``),
// because a scope path has one command mount.

/// A command of the Jump to Session list.
nonisolated enum SessionJumpListVerb: CaseIterable, Sendable {
  /// Go to Session: shows a session of the list.
  case goToSession

  /// Close Jump List: runs the close action of the host.
  case closeJumpList

  /// The place of Close Jump List in the menu bar: the place of the standard
  /// Cancel of EditorKit, in the Edit menu.
  static let closeMenu = MenuPlacement(path: .edit, group: "cancel", order: 0)

  /// The command id of the verb.
  var id: CommandID {
    switch self {
    case .goToSession: AgentCommandVerb.jumpToSession.id
    case .closeJumpList: .cancel
    }
  }

  /// The title that the menus and the palette show.
  var title: String {
    switch self {
    case .goToSession: String(localized: "Go to Session", bundle: .module)
    case .closeJumpList: String(localized: "Close Jump List", bundle: .module)
    }
  }

  /// The presentation of the verb. Go to Session has the icon and the menu
  /// place of Jump to Session, and no key of its own: the default action
  /// binds Return. Close Jump List has Esc and the menu place of Cancel.
  var presentation: AgentCommandPresentation {
    switch self {
    case .goToSession:
      AgentCommandPresentation(
        id: id, title: title, icon: AgentCommandVerb.jumpToSession.icon, menu: AgentCommandVerb.jumpToSession.menu,
        contextMenu: nil)
    case .closeJumpList:
      AgentCommandPresentation(
        id: id, title: title, icon: EditorSymbol.action(.dismiss).systemImage, menu: Self.closeMenu,
        contextMenu: nil, key: StandardChords.leave)
    }
  }
}

/// The live values of one ``SessionJumpList``. The mount of the list writes
/// them on each update, and the commands read them when they run.
@MainActor final class SessionJumpListTarget {
  /// The entries of the list.
  var entries: [SessionPathEntry] = []

  /// The entries that the filter shows, in list order.
  var shown: [SessionPathEntry] = []

  /// The id of the selected row, or `nil`.
  var selection: SessionId?

  /// Shows the session with an id.
  var choose: (SessionId) -> Void = { _ in }

  /// The close action of the host, or `nil`.
  var close: (() -> Void)?

  /// The nav controller of the list, or `nil` before the mount gives the
  /// system of the list (``useNavigation(of:)``).
  private(set) var nav: NavModeController?

  /// The system of ``nav``.
  private weak var navSystem: CommandSystem?

  /// Makes the nav controller of the list over `system`, when the list has
  /// no controller yet or `system` is not the system of its controller. The
  /// controller keeps its focus memory while the system stays the same.
  ///
  /// - Parameter system: The system that the list registers in.
  func useNavigation(of system: CommandSystem) {
    guard nav == nil || navSystem !== system else { return }
    nav = NavModeController(system: system)
    navSystem = system
  }

  /// The session that Go to Session shows for `payload`.
  ///
  /// - Parameter payload: The payload of the invocation, or `nil`.
  /// - Returns: The session of the list that the payload names, or with no
  ///   session in the payload the choice of Return
  ///   (``SessionJumpList/returnChoice(selection:shown:)``). `nil` when there
  ///   is no such session.
  func session(for payload: CommandPayload?) -> SessionId? {
    guard let raw = AgentCommandPayload.string(AgentCommandPayload.sessionKey, in: payload) else {
      return SessionJumpList.returnChoice(selection: selection, shown: shown)
    }
    return entries.first { $0.sessionId.rawValue == raw }?.sessionId
  }

  /// The availability of `verb` with `payload`.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - payload: The payload of the invocation, or `nil`.
  /// - Returns: The availability.
  func availability(of verb: SessionJumpListVerb, payload: CommandPayload?) -> Availability {
    switch verb {
    case .goToSession: session(for: payload) == nil ? .noSessionToShow : .available
    case .closeJumpList: close == nil ? .noCloseAction : .available
    }
  }

  /// Runs `verb` with `payload`.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - payload: The payload of the invocation, or `nil`.
  /// - Returns: `true` when the verb ran.
  func run(_ verb: SessionJumpListVerb, payload: CommandPayload?) -> Bool {
    switch verb {
    case .goToSession:
      guard let session = session(for: payload) else { return false }
      choose(session)
      return true
    case .closeJumpList:
      guard let close else { return false }
      close()
      return true
    }
  }
}

/// One command of the Jump to Session list: a verb, the payload of the
/// invocation and the target of the list.
///
/// The command is a value, as EditorKit requires. It holds its target
/// weakly, so a registry that outlives the list does not keep the list.
nonisolated struct SessionJumpListCommand: EditorCommands.Command {
  /// The verb of the command.
  let verb: SessionJumpListVerb

  /// The target of the list.
  weak let target: SessionJumpListTarget?

  /// The payload of the invocation, or `nil`.
  let payload: CommandPayload?

  var id: CommandID { verb.id }

  var title: String { verb.title }

  /// Tells if the verb can run at the target of the list.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: `.jumpListNotShown` with no target, otherwise the
  ///   availability at the target.
  func availability(in context: CommandContext) -> Availability {
    CommandTargetAccess.availability(at: target, unavailable: .jumpListNotShown) { target in
      target.availability(of: verb, payload: payload)
    }
  }

  /// Runs the verb at the target of the list. With no target, the run
  /// declines.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: `true` when the verb ran.
  func run(in context: CommandContext) -> Bool {
    CommandTargetAccess.run(at: target) { $0.run(verb, payload: payload) }
  }

  /// The EditorKit definition of `verb` for `target`.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - target: The target of the list.
  /// - Returns: The definition.
  static func definition(of verb: SessionJumpListVerb, for target: SessionJumpListTarget) -> CommandDefinition {
    CommandDefinition(verb.presentation, target: target) { target, payload in
      SessionJumpListCommand(verb: verb, target: target, payload: payload)
    }
  }
}

/// Registers and removes the commands of one ``SessionJumpList`` at the path
/// of its scope.
enum SessionJumpListCommands {
  /// Registers Close Jump List at `path`, binds Go to Session as the default
  /// action of `path`, which takes Return and Command-Return from the filter
  /// field, and then registers the `nav.*` commands of the nav controller of
  /// `target` with `path` as their layer.
  ///
  /// The `nav.*` commands come last, so Esc and Return at `path` reach Close
  /// Jump List and Go to Session before `nav.drillOut` and `nav.drillIn`.
  ///
  /// - Parameters:
  ///   - target: The target of the list.
  ///   - path: The path of the scope of the list.
  ///   - registry: The registry to register into.
  static func register(_ target: SessionJumpListTarget, at path: FocusPath, into registry: inout CommandRegistry) {
    registry.register(SessionJumpListCommand.definition(of: .closeJumpList, for: target), at: path)
    registry.bindDefaultAction(
      SessionJumpListCommand.definition(of: .goToSession, for: target), at: path, takesReturnInFields: true)
    if let nav = target.nav {
      registerNavCommands(controller: nav, layer: path, into: &registry)
    }
  }

  /// Removes each command of the list at `path`: the commands of the list,
  /// and the `nav.*` commands of the nav controller of `target`.
  ///
  /// - Parameters:
  ///   - target: The target of the list.
  ///   - path: The path of the scope of the list.
  ///   - registry: The registry to remove the commands from.
  static func deregister(_ target: SessionJumpListTarget, at path: FocusPath, from registry: inout CommandRegistry) {
    registry.unregister(SessionJumpListVerb.closeJumpList.id, at: path)
    registry.unbindDefaultAction(SessionJumpListVerb.goToSession.id, at: path)
    guard let nav = target.nav else { return }
    for definition in makeNavCommands(controller: nav, layer: path) {
      registry.unregister(definition.id, at: path)
    }
  }
}

/// The reasons of a command of the Jump to Session list that cannot run.
nonisolated extension Availability {
  /// The availability of a command of the list when the list is gone.
  static var jumpListNotShown: Availability {
    .unavailable(reason: String(localized: "The jump list is not shown.", bundle: .module))
  }

  /// The availability of Go to Session when no session of the list
  /// matches the filter.
  static var noSessionToShow: Availability {
    .unavailable(reason: String(localized: "No session matches the filter.", bundle: .module))
  }

  /// The availability of Close Jump List when the host gives no close
  /// action.
  static var noCloseAction: Availability {
    .unavailable(reason: String(localized: "The jump list cannot close.", bundle: .module))
  }
}
