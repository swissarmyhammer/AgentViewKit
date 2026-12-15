import EditorCommands
import EditorCommandsUI
import SwiftUI

// The commands of a button in the scope of its own item (card ^y9b0k3f).
//
// A button of an item, such as the chevron of a reasoning block, a
// suggestion chip, the microphone or a button of the action row of a
// message, runs a command: a press, Space on the focused button, a menu row
// and the palette run the same command. The item adds its commands at the
// path of its own scope with EditorKit `.commandContribution(from:_:)`, next
// to the one mount of that path, and the button is the command button of
// EditorKit (`EditorButton(command:)` or `EditorToolbarButton(command:)`),
// which shows the title, the enabled state and the key of the command.
// The command button draws nothing until its command is registered, so the
// contribution is on a view with no size next to the button, which always
// appears, and not on the button.
//
// An item adds its commands only in its own scope: the nearest enclosing
// scope ends with the segment of the item. In another scope, two items would
// add one id at one path. Out of its scope, for example with no command
// system or in the picture of a static row, the button runs the action of
// the item, with the same look.

/// The test of the own scope of an item.
enum OwnScopeCommands {
  /// The owner of each contribution of the kit, which EditorKit uses to
  /// sort the contributions at one path.
  static let owner = "AgentViewKit"

  /// Tells if the nearest enclosing scope at `path` is the scope of the
  /// item of `segment`.
  ///
  /// - Parameters:
  ///   - path: The path of the nearest enclosing scope, or `nil`.
  ///   - segment: The segment of the scope of the item.
  /// - Returns: `true` when the last segment of `path` is `segment`.
  static func isOwn(_ path: FocusPath?, segment: FocusSegment) -> Bool {
    path?.segments.last == segment
  }
}

/// A view that adds the commands of an item at the scope of the item and
/// shows the command form of its content there, or shows the action form of
/// its content out of that scope.
struct OwnScopeCommandView<Bound: View, Unbound: View>: View {
  /// The segment of the scope of the item.
  let segment: FocusSegment

  /// Gives the commands of the item. The contribution reads it at each
  /// update, so the newest state of the item reaches the commands.
  let definitions: @MainActor () -> [CommandDefinition]

  /// The content in the scope of the item: the command buttons.
  @ViewBuilder let bound: () -> Bound

  /// The content out of the scope of the item: the buttons that run the
  /// actions of the item.
  @ViewBuilder let unbound: () -> Unbound

  /// The command system of the window, or `nil`.
  @Environment(\.commandSystem) private var system

  /// The path of the nearest enclosing scope, or `nil` above each scope.
  @Environment(\.commandScopePath) private var path

  var body: some View {
    if system != nil, OwnScopeCommands.isOwn(path, segment: segment) {
      // The contribution is next to the content, not on it: see
      // ``OwnScopeContribution``.
      ZStack {
        OwnScopeContribution(definitions: definitions)
        bound()
      }
    } else {
      unbound()
    }
  }
}

/// Makes a plain click on a view run a command of the item that the item
/// added at its own scope, the same command as its key, as its default
/// action (EditorKit `.runsDefaultActionOnClick()`).
///
/// A click on a control inside the view, such as the button of the command,
/// runs only that control. The modifier acts only in the scope of the item
/// (``OwnScopeCommands/isOwn(_:segment:)``): out of it, such as with no
/// command system or in the picture of a static row, it changes nothing, and
/// the buttons of the item run its actions.
private struct OwnScopeClick: ViewModifier {
  /// The segment of the scope of the item.
  let segment: FocusSegment

  /// The id of the command that the click runs, which the item registered.
  let command: CommandID

  /// The command system of the window, or `nil`.
  @Environment(\.commandSystem) private var system

  /// The path of the nearest enclosing scope, or `nil` above each scope.
  @Environment(\.commandScopePath) private var path

  @ViewBuilder func body(content: Content) -> some View {
    if system != nil, OwnScopeCommands.isOwn(path, segment: segment) {
      content
        .runsDefaultActionOnClick()
        .defaultActionCommand(existing: command)
    } else {
      content
    }
  }
}

extension View {
  /// Makes a plain click on this view run `command` in the scope of the item
  /// of `segment`: Return runs it as the default action of the scope, and so
  /// does the click.
  ///
  /// - Parameters:
  ///   - command: The id of the command, which the item adds at its scope
  ///     (``OwnScopeCommandView``).
  ///   - segment: The segment of the scope of the item.
  /// - Returns: The view, with its click.
  func clickRuns(_ command: CommandID, inScopeOf segment: FocusSegment) -> some View {
    modifier(OwnScopeClick(segment: segment, command: command))
  }
}

/// A view with no size that adds the commands of an item at the nearest
/// enclosing scope while it is on screen.
///
/// The view always appears, also while the content of the item draws
/// nothing. A content that is only the button of a command of the item, such
/// as the chevron of a reasoning block or a suggestion chip, draws nothing
/// before the command is registered. A contribution on that content would
/// never appear, and the command would never register.
private struct OwnScopeContribution: View {
  /// Gives the commands of the item.
  let definitions: @MainActor () -> [CommandDefinition]

  var body: some View {
    Color.clear
      .frame(width: 0, height: 0)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
      .commandContribution(from: OwnScopeCommands.owner, definitions)
  }
}

/// A command that runs a block of the view that added it, available while
/// another block of the view says so.
///
/// `Command.run(in:)` is a `nonisolated` requirement, so the run goes to the
/// main actor through `MainActor.assumeIsolated`, as the Cancel command of
/// EditorKit does.
nonisolated struct KitActionCommand: EditorCommands.Command {
  /// The command id.
  let id: CommandID

  /// The title of the command.
  let title: String

  /// Tells if the command can run now.
  let isAvailable: @MainActor () -> Bool

  /// The availability while the command cannot run.
  let unavailable: Availability

  /// Runs the command.
  let action: @MainActor () -> Void

  /// Available while ``isAvailable`` is `true`; otherwise ``unavailable``,
  /// so the key of the command goes on to the next binding.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: The availability.
  func availability(in context: CommandContext) -> Availability {
    MainActor.assumeIsolated { isAvailable() } ? .available : unavailable
  }

  /// Runs the action.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: `true`: the action always handles the command.
  func run(in context: CommandContext) -> Bool {
    MainActor.assumeIsolated { action() }
    return true
  }
}

/// The surface of one command of the kit: what the menus, the palette and
/// the buttons show.
nonisolated struct KitCommandPresentation: Sendable {
  /// The command id.
  let id: CommandID

  /// The title of the menus and the palette.
  let title: String

  /// The caption of a command button, or `nil` for the title.
  var buttonTitle: String?

  /// The SF Symbol of the command.
  var icon: String?

  /// The place in the menu bar, or `nil`.
  var menu: MenuPlacement?

  /// The place in the context menu of the item, or `nil`.
  var contextMenu: ContextMenuPlacement?

  /// The CUA key of the command, or `nil`.
  var key: KeyChord?
}

extension CommandDefinition {
  /// The definition of a command of the kit that runs `action`.
  ///
  /// - Parameters:
  ///   - presentation: What the menus, the palette and the buttons show.
  ///   - unavailable: The availability while `isAvailable` is `false`.
  ///   - isAvailable: Tells if the command can run now. The registry reads
  ///     it each time it checks the command, on the main actor.
  ///   - action: Runs the command, on the main actor.
  /// - Returns: The definition.
  static func kitAction(
    _ presentation: KitCommandPresentation, unavailable: Availability = .available,
    isAvailable: @escaping @MainActor () -> Bool = { true }, _ action: @escaping @MainActor () -> Void
  ) -> CommandDefinition {
    CommandDefinition(
      id: presentation.id, title: .static(presentation.title),
      buttonTitle: presentation.buttonTitle.map(CommandTitle.static), icon: presentation.icon,
      menu: presentation.menu, contextMenu: presentation.contextMenu,
      keys: presentation.key.map { [.cua: $0] } ?? [:],
      make: { _ in
        KitActionCommand(
          id: presentation.id, title: presentation.title, isAvailable: isAvailable, unavailable: unavailable,
          action: action)
      })
  }
}
