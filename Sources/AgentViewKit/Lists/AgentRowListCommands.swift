import AgentViewKitStyle
import AppKit
import EditorCommands
import EditorCommandsUI
import SwiftUI

// MARK: - Target

/// The live values of one ``AgentRowList``: the focus segment of each row in
/// list order, its open action and the scroll proxy of its stack.
///
/// The rows of one list can have segments of different kinds, such as a
/// server row and a tool row. The target finds a row by its whole segment, so
/// two rows of different kinds can have the same id.
///
/// The mount of the list keeps the values current. The open command reads
/// the row of its invocation path from the target, and the `nav.*` commands
/// of the list ask the target to reveal a row that the lazy stack has not
/// made (`NavScroller`).
@MainActor
final class AgentRowListTarget: NavScroller {
  /// The path of the scope of the list, or `nil` before the mount gives it.
  var listPath: FocusPath?

  /// The focus segment of each row, in list order.
  var rowSegments: [FocusSegment] = []

  /// The action that opens the row with a focus segment, or `nil` for a list
  /// whose rows do not open.
  var open: ((FocusSegment) -> Void)?

  /// Whether a click opens a row (``AgentRowOpenTrigger/click``), so the
  /// double click of the keymap runs ``AgentRowListRepeatClickCommand`` and not
  /// the open command.
  var opensOnClick = false

  /// The proxy of the scroll view of the list, or `nil` before the list
  /// shows.
  var proxy: ScrollViewProxy?

  /// Gives the path of the scope of the text input that has the focus of the
  /// window of the list, or `nil` when no text input has the focus. The open
  /// command reads it for the keys that Command modifies, such as
  /// Command-O. While a text input has the focus, the key router of the
  /// window (`.commandKeyRouting()`) gives such a key to the registry, but
  /// not a text edit chord such as Command-Down Arrow
  /// (`StandardChords.textScopeKeys`).
  var textInputPath: @MainActor () -> FocusPath? = { nil }

  /// The focus segment of the row on `path`.
  ///
  /// - Parameter path: The invocation path of a command.
  /// - Returns: The last segment of the path that is the segment of a row of
  ///   the list, or `nil` when the path is not in a row.
  func rowSegment(on path: FocusPath) -> FocusSegment? {
    path.segments.last { rowSegments.contains($0) }
  }

  /// Tells if the row on `path` can open.
  ///
  /// - Parameter path: The invocation path of a command.
  /// - Returns: `true` when the list opens its rows and `path` is in a row.
  func canOpen(at path: FocusPath) -> Bool {
    open != nil && rowSegment(on: path) != nil
  }

  /// Opens the row on `path`.
  ///
  /// - Parameter path: The invocation path of a command.
  /// - Returns: `true` when the list opened a row.
  func openRow(at path: FocusPath) -> Bool {
    guard let open, let segment = rowSegment(on: path) else { return false }
    open(segment)
    return true
  }

  /// Scrolls the stack to the row after or before the row on `path`, so the
  /// lazy stack makes it, and names the scope of that row (EditorKit
  /// §9.11 stay-put reveal). The next row is the next segment in list order,
  /// of any kind.
  ///
  /// - Parameters:
  ///   - direction: The direction of the stalled move: down for the next
  ///     row, up for the row before. Left and right reveal nothing.
  ///   - path: The focused scope that the stay-put was decided from.
  /// - Returns: `.target` with the path of the neighbouring row, or `.none`
  ///   past either end of the list, off a row, or across.
  func reveal(toward direction: Direction, from path: FocusPath) async -> NavReveal {
    guard let offset = Self.rowOffset(of: direction), let listPath, let segment = rowSegment(on: path),
      let index = rowSegments.firstIndex(of: segment), rowSegments.indices.contains(index + offset)
    else { return .none }
    let next = rowSegments[index + offset]
    proxy?.scrollTo(AgentRowEntryID.row(next))
    return .target(listPath.appending(next))
  }

  /// How many rows a move in `direction` goes.
  ///
  /// - Parameter direction: The direction of a move.
  /// - Returns: One on down, minus one on up, or `nil` for a move across the
  ///   rows.
  private static func rowOffset(of direction: Direction) -> Int? {
    switch direction {
    case .down: 1
    case .up: -1
    case .left, .right: nil
    }
  }
}

// MARK: - Open command

/// The command that opens the row of its invocation path: Return,
/// Command-O, Command-Down Arrow or Space on a selected row of an
/// ``AgentRowList``.
///
/// The list registers the command at its own scope, before its `nav.*`
/// commands, so Return reaches it before `nav.drillIn`. At a row of a list
/// that opens its rows, the command is available and opens the row. Off a
/// row, or in a list whose rows do not open, it is unavailable, and Return
/// goes on to `nav.drillIn`. The command holds its target weakly, so a
/// registry that outlives the list does not keep the target.
nonisolated struct AgentRowListOpenCommand: EditorCommands.Command {
  /// The id of the command.
  static let commandID: CommandID = "agentRowList.open"

  /// The target of the list that registered the command.
  weak let target: AgentRowListTarget?

  var id: CommandID { Self.commandID }

  var title: String { String(localized: "Open", bundle: .module) }

  /// Tells if the row of the invocation path can open.
  ///
  /// The command is not available while a text input in the list has the
  /// focus, such as a rename field in a row, so Return, Command-O,
  /// Command-Down Arrow and Space stay the keys of the field
  /// (``TextInputFocus/availability(in:editingPath:)``).
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: The availability.
  func availability(in context: CommandContext) -> Availability {
    MainActor.assumeIsolated {
      guard let target, target.canOpen(at: context.path) else {
        return .unavailable(reason: String(localized: "No row is selected.", bundle: .module))
      }
      return TextInputFocus.gate(
        .available, hasKey: true, in: context.handlingScope, editingPath: target.textInputPath)
    }
  }

  func run(in context: CommandContext) -> Bool {
    MainActor.assumeIsolated {
      target?.openRow(at: context.path) ?? false
    }
  }

  /// The keys of the command after Return, in the CUA keymap: Command-O and
  /// Command-Down Arrow, the Open keys of the Finder (decision of the user,
  /// 2026-12-07), and Space (card ^rzf0y6k).
  ///
  /// Space does not fight Press (`control.press`) of EditorKit, which binds
  /// Space at the scope of each focused EditorKit control (EditorKit
  /// `bindPress(_:at:)`, after the pinned revision). The scope of a control
  /// in a row is nearer to the focus than the scope of the list, so Space on
  /// a focused control presses that control. Space on a focused row, which
  /// is no control scope, goes on to this command and opens the row.
  static let secondaryKeys = [AgentKeymap.open, StandardChords.open, KeyChord.space]

  /// The EditorKit definition of the command for `target`, bound to Return
  /// in the CUA and the Vim keymap, as `nav.drillIn` is.
  ///
  /// - Parameter target: The target of the list.
  /// - Returns: The definition.
  static func definition(for target: AgentRowListTarget) -> CommandDefinition {
    CommandDefinition(
      id: commandID,
      title: .static(String(localized: "Open", bundle: .module)),
      keys: [.cua: KeyChord.return, .vim: KeyChord.return],
      make: { [weak target] _ in
        AgentRowListOpenCommand(target: target)
      })
  }
}

// MARK: - Repeat click command

/// The command that the second click of a double click runs in a list that
/// opens its rows on a click (``AgentRowOpenTrigger/click``).
///
/// The first click of the double click opened the row already, and the host
/// moved the focus to the opened item. The command does nothing and takes the
/// click, so the second click neither opens the row again nor moves the focus
/// back to the row. It stands in no menu and no palette.
nonisolated struct AgentRowListRepeatClickCommand: EditorCommands.Command {
  /// The id of the command.
  static let commandID: CommandID = "agentRowList.repeatClick"

  var id: CommandID { Self.commandID }

  var title: String { String(localized: "Open", bundle: .module) }

  func availability(in context: CommandContext) -> Availability { .available }

  func run(in context: CommandContext) -> Bool { true }

  /// The EditorKit definition of the command, bound to the double click
  /// (`StandardChords.openClick`) in each keymap mode, and in no surface.
  static let definition = CommandDefinition(
    id: commandID,
    title: .static(String(localized: "Open", bundle: .module)),
    keys: [.cua: StandardChords.openClick],
    isVisible: { _ in false },
    make: { _ in AgentRowListRepeatClickCommand() })
}

// MARK: - Registration

/// Registers and removes the commands of one ``AgentRowList`` at the path of
/// its scope: the open command and the `nav.*` commands of EditorKit, with
/// the list as their layer.
///
/// The list registers the `nav.*` commands itself, so that the arrow keys,
/// Return and Esc move the selection in each host, as the keys of a native
/// list did. A host that registers the `nav.*` commands at the root of its
/// window keeps them for each other scope: the commands of the list are
/// nearer to a row, so a key on a row reaches them first.
enum AgentRowListRegistration {
  /// Registers the scope node, the open command and the `nav.*` commands at
  /// `path`.
  ///
  /// The open command registers first. `CommandRegistry.register` binds the
  /// keys of a definition after the keys that stand at the path, and the
  /// first binding of a key that is available wins, so Return reaches the
  /// open command before `nav.drillIn`. A second call removes the bindings
  /// of the first one and binds them again in the same order.
  ///
  /// - Parameters:
  ///   - target: The target of the list.
  ///   - nav: The nav controller of the list, which reveals the rows of the
  ///     lazy stack through `target`.
  ///   - path: The path of the scope of the list.
  ///   - registry: The registry to register into.
  static func register(
    _ target: AgentRowListTarget, nav: NavModeController, at path: FocusPath,
    into registry: inout CommandRegistry
  ) {
    registry.tree = registry.tree.merging(nil, by: .host, at: path)
    registry.register(AgentRowListOpenCommand.definition(for: target), at: path)
    AgentCommandRegistration.bindSecondaryKeys(
      AgentRowListOpenCommand.secondaryKeys, to: AgentRowListOpenCommand.commandID, group: nil, at: path,
      into: &registry)
    bindDoubleClick(of: target, at: path, into: &registry)
    registerNavCommands(controller: nav, layer: path, into: &registry)
  }

  /// Binds the double click: to the open command, so a row of
  /// ``AgentRowOpenTrigger/doubleClick`` opens on it, or, in a list that opens
  /// on a click, to ``AgentRowListRepeatClickCommand``.
  ///
  /// - Parameters:
  ///   - target: The target of the list.
  ///   - path: The path of the scope of the list.
  ///   - registry: The registry to bind into.
  private static func bindDoubleClick(
    of target: AgentRowListTarget, at path: FocusPath, into registry: inout CommandRegistry
  ) {
    if target.opensOnClick {
      registry.register(AgentRowListRepeatClickCommand.definition, at: path)
    } else {
      registry.unregister(AgentRowListRepeatClickCommand.commandID, at: path)
      AgentCommandRegistration.bindSecondaryKeys(
        [StandardChords.openClick], to: AgentRowListOpenCommand.commandID, group: nil, at: path, into: &registry)
    }
  }

  /// Removes the open command, the `nav.*` commands and the `.host` part of
  /// the scope node at `path`, which ``register(_:nav:at:into:)`` wrote.
  ///
  /// `CommandRegistry.unregister` also removes each key of a command. The
  /// `.scope` part that `.commandScope` wrote at the same path stays.
  ///
  /// - Parameters:
  ///   - nav: A nav controller, which names the `nav.*` commands.
  ///   - path: The path of the scope of the list.
  ///   - registry: The registry to remove the commands from.
  static func deregister(nav: NavModeController, at path: FocusPath, from registry: inout CommandRegistry) {
    registry.unregister(AgentRowListOpenCommand.commandID, at: path)
    registry.unregister(AgentRowListRepeatClickCommand.commandID, at: path)
    for definition in makeNavCommands(controller: nav, layer: path) {
      registry.unregister(definition.id, at: path)
    }
    registry.tree = registry.tree.removing(.host, at: path)
  }
}

// MARK: - Mount

/// The zero-size view that keeps the target of an ``AgentRowList`` current,
/// and its commands registered.
///
/// SwiftUI calls `updateNSView` after each change of the values, so the
/// target has the current rows and the current open action. The mount
/// registers through an `AgentScopeMount` (`AgentViewKitStyle`), so the newest mount of a path
/// registers, and the teardown of an older mount does not remove the
/// commands of a newer one.
struct AgentRowListMount: NSViewRepresentable {
  /// The values of the list that the mount writes to its target.
  struct Values {
    /// The system to register in.
    let system: CommandSystem
    /// The path of the scope of the list.
    let path: FocusPath
    /// The focus segment of each row, in list order.
    let rowSegments: [FocusSegment]
    /// The action that opens the row with a focus segment, or `nil`.
    let open: ((FocusSegment) -> Void)?
    /// Whether a click opens a row (``AgentRowOpenTrigger/click``).
    let opensOnClick: Bool
    /// The proxy of the scroll view of the list.
    let proxy: ScrollViewProxy
  }

  /// The target to keep current.
  let target: AgentRowListTarget

  /// The values of the list.
  let values: Values

  /// The registration of the list at its path, and the nav controller of the
  /// system that the list registers in.
  final class Coordinator {
    /// The nav controller of the list.
    var nav: NavModeController

    /// The system of ``nav``.
    var navSystem: CommandSystem

    /// The registration of the list at its path.
    let scopeMount: AgentScopeMount

    /// Makes a coordinator with a nav controller over `system` that reveals
    /// the rows through `target`.
    ///
    /// - Parameters:
    ///   - system: The system that the list registers in.
    ///   - target: The target of the list.
    init(system: CommandSystem, target: AgentRowListTarget) {
      let nav = NavModeController(system: system, scroller: target)
      self.nav = nav
      navSystem = system
      scopeMount = AgentScopeMount { path, registry in
        AgentRowListRegistration.deregister(nav: nav, at: path, from: &registry)
      }
    }

    /// The nav controller of `system`, made again when the system of the
    /// list changes.
    ///
    /// - Parameters:
    ///   - system: The system that the list registers in.
    ///   - target: The target of the list.
    /// - Returns: The nav controller.
    func nav(for system: CommandSystem, target: AgentRowListTarget) -> NavModeController {
      if navSystem !== system {
        nav = NavModeController(system: system, scroller: target)
        navSystem = system
      }
      return nav
    }
  }

  func makeCoordinator() -> Coordinator {
    Coordinator(system: values.system, target: target)
  }

  func makeNSView(context: Context) -> NSView {
    apply(to: context.coordinator)
    let view = NSView(frame: .zero)
    target.textInputPath = TextInputFocus.editingPathReader(of: view) {
      [weak system = values.system] in system
    }
    return view
  }

  func updateNSView(_ nsView: NSView, context: Context) {
    target.textInputPath = TextInputFocus.editingPathReader(of: nsView) {
      [weak system = values.system] in system
    }
    apply(to: context.coordinator)
  }

  static func dismantleNSView(_ nsView: NSView, coordinator: Coordinator) {
    coordinator.scopeMount.unmount()
  }

  /// Writes the values to the target, and registers the commands of the
  /// list at its path.
  ///
  /// - Parameter coordinator: The coordinator, which holds the path.
  private func apply(to coordinator: Coordinator) {
    target.listPath = values.path
    target.rowSegments = values.rowSegments
    target.open = values.open
    target.opensOnClick = values.opensOnClick
    target.proxy = values.proxy
    let nav = coordinator.nav(for: values.system, target: target)
    coordinator.scopeMount.mount(at: values.path, in: values.system) { [target, path = values.path] registry in
      AgentRowListRegistration.register(target, nav: nav, at: path, into: &registry)
    }
  }
}
