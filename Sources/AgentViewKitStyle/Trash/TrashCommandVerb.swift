import EditorCommands
import EditorSwiftUI

/// The commands of a Trash, with the ids that each view kit and each host
/// shares.
///
/// A ``TrashList`` registers ``putBack``, ``emptyTrash`` and
/// ``deleteImmediately`` at the command scope path of its caller. A list
/// scope of the caller registers ``moveToTrash`` and ``showTrash`` with its
/// own closures (``TrashCommands``). The deepest scope wins, so Command-Delete
/// is Move to Trash in a list and Put Back in the Trash.
public nonisolated enum TrashCommandVerb: String, CaseIterable, Sendable {
  /// Move to Trash: the list of the caller moves its selection to the Trash.
  case moveToTrash = "trash.moveToTrash"

  /// Put Back: the Trash gives each selected item back.
  case putBack = "trash.putBack"

  /// Empty Trash: the Trash erases each item, after an alert.
  case emptyTrash = "trash.emptyTrash"

  /// Delete Immediately: the Trash erases each selected item, after an alert.
  case deleteImmediately = "trash.deleteImmediately"

  /// Show Trash: the caller shows its Trash.
  case showTrash = "trash.show"

  /// The verbs that a ``TrashList`` registers at the path of its caller.
  static let listVerbs: [TrashCommandVerb] = [.putBack, .emptyTrash, .deleteImmediately]

  /// The name of the menu group of the trash commands.
  private static let menuGroup = "trash"

  /// The context menu group of the trash commands when the caller gives
  /// none. The Trash list's own commands use it, and Move to Trash uses it by
  /// default.
  public static let defaultContextMenuGroup = 0

  /// The command id of the verb.
  public var id: CommandID { CommandID(rawValue) }

  /// The default keys of the verb, as Finder and Mail bind them. The first
  /// chord is the chord that a menu shows. A verb with no default key has
  /// none.
  public var chords: [KeyChord] {
    switch self {
    case .moveToTrash: TrashChords.moveToTrash
    case .putBack: [TrashChords.putBack]
    case .emptyTrash: TrashChords.emptyTrash
    case .deleteImmediately: [TrashChords.deleteImmediately]
    case .showTrash: []
    }
  }

  /// The title of the verb in the command palette.
  ///
  /// This is the one place that decides the palette titles. Move to Trash
  /// names the noun of the caller when the caller gives one, such as "Move
  /// Session to Trash", and is "Move to Trash", as in Finder and Mail, with
  /// no noun. The other verbs have the Finder titles and take no noun.
  ///
  /// Only the palette shows the noun (`CommandDefinition.paletteTitle`). The
  /// menu bar, a context menu and the keybindings editor show
  /// ``buttonTitle``, the Finder title with no noun (decision of the user,
  /// 2026-12-07).
  ///
  /// - Parameter noun: The noun of the items of the caller, such as
  ///   "Session", "Task" or "MCP Server", or `nil` for none.
  /// - Returns: The localized title.
  public func title(noun: String?) -> String {
    switch self {
    case .moveToTrash:
      guard let noun else { return buttonTitle }
      return String(
        localized: "trash.move-noun-to-trash", defaultValue: "Move \(noun) to Trash", bundle: .module,
        comment: "The title of Move to Trash with the noun of the items of the list, such as Move Task to Trash.")
    case .putBack, .emptyTrash, .deleteImmediately, .showTrash:
      return buttonTitle
    }
  }

  /// The title of the verb with no noun: the title of a command button, and
  /// the Finder title of the verb.
  public var buttonTitle: String {
    switch self {
    case .moveToTrash: String(localized: "Move to Trash", bundle: .module)
    case .putBack: String(localized: "Put Back", bundle: .module)
    case .emptyTrash: String(localized: "Empty Trash…", bundle: .module)
    case .deleteImmediately: String(localized: "Delete Immediately…", bundle: .module)
    case .showTrash: String(localized: "Show Trash", bundle: .module)
    }
  }

  /// The place of the verb in the File menu, in the order of the verbs.
  var menuPlacement: MenuPlacement {
    let order = Self.allCases.firstIndex(of: self) ?? 0
    return MenuPlacement(path: .file, group: Self.menuGroup, order: Double(order))
  }

  /// The place of the verb in a context menu, in a group of the caller: the
  /// verbs that act on the selection show there, with the Finder title
  /// (``buttonTitle``). Empty Trash and Show Trash do not.
  ///
  /// - Parameter group: The context menu group, for example the last group of
  ///   the caller, as Finder puts Move to Trash in its own last group.
  /// - Returns: The place, or `nil` for a verb that a context menu does not
  ///   show.
  func contextMenuPlacement(group: Int) -> ContextMenuPlacement? {
    switch self {
    case .moveToTrash, .putBack, .deleteImmediately:
      ContextMenuPlacement(group: group, order: menuPlacement.order, title: buttonTitle)
    case .emptyTrash, .showTrash:
      nil
    }
  }

  /// The EditorKit definition of the verb.
  ///
  /// - Parameters:
  ///   - noun: The noun of the items of the caller, or `nil`.
  ///   - contextMenuGroup: The context menu group of the caller.
  ///     ``defaultContextMenuGroup`` by default.
  ///   - isVisible: Tells if the menus and the palette show the command in a
  ///     context. Always by default.
  ///   - make: The value factory of the command.
  /// - Returns: The definition, with the first chord of the verb as its CUA
  ///   key. Its title is ``buttonTitle``, with no noun. With a noun, its
  ///   palette title is ``title(noun:)``; with no noun, the palette shows the
  ///   title.
  func definition(
    noun: String? = nil, contextMenuGroup: Int = TrashCommandVerb.defaultContextMenuGroup,
    isVisible: @escaping @Sendable (CommandContext) -> Bool = { _ in true },
    make: @escaping @Sendable (CommandPayload?) -> any Command
  ) -> CommandDefinition {
    CommandDefinition(
      id: id, title: .static(buttonTitle), paletteTitle: noun.map { .static(title(noun: $0)) },
      buttonTitle: .static(buttonTitle),
      icon: self == .moveToTrash ? EditorSymbol.tool(.delete).systemImage : nil, menu: menuPlacement,
      contextMenu: contextMenuPlacement(group: contextMenuGroup), keys: chords.first.map { [.cua: $0] } ?? [:],
      isVisible: isVisible,
      make: make)
  }

  /// Registers `definition` of the verb at `path`, and binds each chord of
  /// the verb after the first one in the CUA layer of `path`.
  ///
  /// The source of each binding is the id of the verb, so
  /// `CommandRegistry.unregister(_:at:)` of the id removes each key, and a
  /// second registration does not add a key again.
  ///
  /// - Parameters:
  ///   - definition: The definition of the verb.
  ///   - path: The path of the scope.
  ///   - registry: The registry to register into.
  func register(_ definition: CommandDefinition, at path: FocusPath, into registry: inout CommandRegistry) {
    registry.register(definition, at: path)
    for chord in chords.dropFirst() {
      registry.bindKey(chord.asSequence, to: .command(id), mode: .cua, at: path, source: id)
    }
  }
}
