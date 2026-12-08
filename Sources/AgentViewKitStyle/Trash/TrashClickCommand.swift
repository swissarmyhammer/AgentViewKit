import EditorCommands
import SwiftUI

/// The command of a click with a modifier key on a row of a ``TrashList``:
/// a Command-click adds or removes the row, and a Shift-click adds a range.
///
/// EditorKit's `.commandClick(_:command:payload:shape:accessibilityAction:)`
/// takes a bound click in the window before any view sees it. So each row
/// binds its two clicks to these commands, which the list registers at the
/// path of its caller. The command acts on the row of its invocation path.
/// The menus and the palette do not show it.
nonisolated struct TrashClickCommand<Item: TrashListItem>: EditorCommands.Command {
  /// A click with a modifier key.
  nonisolated enum Click: CaseIterable {
    /// A Command-click: adds or removes the row.
    case toggle

    /// A Shift-click: adds the rows up to the nearest selected row.
    case extend

    /// The command id of the click.
    var id: CommandID {
      switch self {
      case .toggle: "trashList.toggleSelection"
      case .extend: "trashList.extendSelection"
      }
    }

    /// The modifier key of the click.
    var modifiers: EventModifiers {
      switch self {
      case .toggle: .command
      case .extend: .shift
      }
    }

    /// The title of the command: the name of its accessibility action.
    var title: String {
      switch self {
      case .toggle: String(localized: "Add to Selection", bundle: .module)
      case .extend: String(localized: "Extend Selection", bundle: .module)
      }
    }
  }

  /// The click of the command.
  let click: Click

  /// The target that the command acts on.
  weak let target: TrashCommandTarget<Item>?

  var id: CommandID { click.id }

  var title: String { click.title }

  func availability(in context: CommandContext) -> Availability {
    MainActor.assumeIsolated {
      guard let target, Self.rowID(on: context.path, in: target) != nil else {
        return .unavailable(reason: String(localized: "The click is on no row of the Trash.", bundle: .module))
      }
      return .available
    }
  }

  func run(in context: CommandContext) -> Bool {
    MainActor.assumeIsolated {
      guard let target, let id = Self.rowID(on: context.path, in: target) else { return false }
      target.select(id, modifiers: click.modifiers)
      return true
    }
  }

  /// The id of the item of the row on `path`, when it is an item of `target`.
  ///
  /// - Parameters:
  ///   - path: The invocation path of the command.
  ///   - target: The target of the list.
  /// - Returns: The id, or `nil`.
  @MainActor private static func rowID(on path: FocusPath, in target: TrashCommandTarget<Item>) -> String? {
    guard let segment = path.segments.last(where: { $0.kind == TrashListScope.rowKind }), let id = segment.id,
      target.orderedItems.contains(where: { $0.id == id })
    else { return nil }
    return id
  }

  /// The EditorKit definition of `click` for `target`. The menus and the
  /// palette do not show it, and it has no key.
  ///
  /// - Parameters:
  ///   - click: The click.
  ///   - target: The target of the list.
  /// - Returns: The definition.
  @MainActor static func definition(of click: Click, for target: TrashCommandTarget<Item>) -> CommandDefinition {
    CommandDefinition(
      id: click.id, title: .static(click.title), isVisible: { _ in false },
      make: { [weak target] _ in TrashClickCommand(click: click, target: target) })
  }
}
