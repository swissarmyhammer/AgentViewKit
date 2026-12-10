import EditorCommands

/// How a command of the kit shows in the surfaces of EditorKit: its id, its
/// titles, its icon, its places in the menus and its key.
///
/// Each verb of the kit gives one presentation.
/// `CommandDefinition.init(_:target:isVisible:make:)` makes the EditorKit
/// definition of the verb from it, so all the verbs of the kit get their
/// definitions in one way.
nonisolated struct AgentCommandPresentation: Sendable {
  /// The command id of the verb, `agent.<verb>`.
  let id: CommandID

  /// The title that the menus and the palette show.
  let title: String

  /// The title that a command button shows, or `nil` for ``title``.
  var buttonTitle: String?

  /// The SF Symbol of the verb, or `nil` for no icon.
  let icon: String?

  /// The place of the verb in the menu bar, or `nil` for no menu.
  let menu: MenuPlacement?

  /// The place of the verb in the context menu, or `nil` for no context
  /// menu.
  let contextMenu: ContextMenuPlacement?

  /// The CUA key of the verb, or `nil` for no key.
  var key: KeyChord?

  /// The standard role that the key of the verb runs, or `nil` for a key
  /// that runs the verb itself. A scope that binds the role registers the
  /// definition with `CommandRegistry.registerWithKeys(_:at:)`, so the key
  /// runs the role walk, such as Command-Y for Quick Look.
  var role: StandardRole?

  /// Tells if each key of the verb keeps its text meaning while an editable
  /// text view has the focus (`CommandDefinition.keysYieldToTextInput`). The
  /// verb stays available, so a menu click and the palette run it.
  var keysYieldToTextInput = false
}

/// The definition of a kit verb from its presentation.
extension CommandDefinition {
  /// Makes the EditorKit definition of a kit verb from its presentation.
  ///
  /// The definition holds `target` weakly, so a registry that outlives the
  /// scope of the target does not keep the target. The key of the
  /// presentation is the key of the CUA keymap.
  ///
  /// - Parameters:
  ///   - presentation: The presentation of the verb.
  ///   - target: The target of the scope that registers the definition.
  ///   - title: The title that the surfaces show, or `nil` for the fixed
  ///     title of the presentation.
  ///   - buttonTitle: A button title that the context gives, in place of the
  ///     button title of the presentation, or `nil`.
  ///   - isVisible: Tells if the command shows in a surface. The default
  ///     shows the command in each surface.
  ///   - make: Makes the command from the target, or `nil` when the target
  ///     is gone, and the payload of the invocation.
  nonisolated init<Target: AnyObject & Sendable>(
    _ presentation: AgentCommandPresentation, target: Target, title: CommandTitle? = nil,
    buttonTitle: CommandTitle? = nil,
    isVisible: @escaping @Sendable (CommandContext) -> Bool = { _ in true },
    make: @escaping @Sendable (_ target: Target?, _ payload: CommandPayload?) -> any Command
  ) {
    var keys: [KeymapMode: KeyChord] = [:]
    keys[.cua] = presentation.key
    self.init(
      id: presentation.id,
      title: title ?? .static(presentation.title),
      buttonTitle: buttonTitle ?? presentation.buttonTitle.map(CommandTitle.static),
      icon: presentation.icon,
      role: presentation.role,
      menu: presentation.menu,
      contextMenu: presentation.contextMenu,
      keys: keys,
      keysYieldToTextInput: presentation.keysYieldToTextInput,
      isVisible: isVisible,
      make: { [weak target] payload in make(target, payload) })
  }
}
