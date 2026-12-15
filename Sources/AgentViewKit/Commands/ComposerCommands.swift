import AgentViewKitStyle
import EditorCommands
import EditorCommandsUI

/// The commands and the keys of the composer, at the scope where its editor
/// is (task ^vwbnk6s, D137).
///
/// Each key of the composer is a binding to a command:
///
/// | Key | Command |
/// | --- | --- |
/// | Return | Send Message (``AgentCommandVerb/send``), the default action of the composer |
/// | Command-Return | Send Now (``AgentCommandVerb/sendNow``) while a turn runs, else Send Message |
/// | Shift-Return | Insert New Line of the editor (EditorKit) |
/// | Command-Period | Stop (``AgentCommandVerb/cancel``) |
/// | Escape | Leave Composer (``AgentCommandVerb/leaveComposer``): the editor loses the focus, and the draft stays |
/// | Command-V | Paste as Attachment (`agent.pasteAttachment`) while the pasteboard holds a file or an image, else the paste of the editor; the command is bound to the Paste role (`std.paste`) with `takesRoleFromInnerBindings`, so it comes before the editor's own paste and Edit > Paste follows the same rule |
///
/// Send Message is the default action of the scope, with
/// `takesReturnInFields` (EditorKit `bindDefaultAction`). While Send Message
/// is available, the editor gives Return and Command-Return to the default
/// action, and Shift-Return stays Insert New Line. While it is not
/// available, for example with an empty draft, the editor keeps Return.
///
/// `takesReturnInFields` binds Command-Return to the default action too. In
/// one keymap layer the first binding that can run wins, so the
/// registration binds Command-Return to Send Now first, in each keymap mode,
/// and then binds the default action. While a turn runs, Command-Return is
/// Send Now. While no turn runs, Send Now is not available, and
/// Command-Return goes on to Send Message.
///
/// Escape is Stop only outside a text input (D137). The thread scope binds
/// Escape to Stop, so the composer binds Escape to Leave Composer at its
/// scope, in each group that the host turns on or off. Leave Composer is
/// available while the editor of the composer has the focus, and
/// it always moves the focus out: it runs `nav.drillOut` when the window has
/// it, and else the editor gives up the focus itself. Thus the key never
/// goes on to Stop. A focus in a control scope inside the composer scope,
/// such as the Stop button in the scope of a host, is outside the text
/// input: there the binding does not apply, and Escape goes on to Stop. In
/// the Vim keymap, the editor takes Escape first in insert mode (Leave
/// Insert Mode).
///
/// The registration follows the rules of the thread scope: it writes no
/// verb of a group that the host turns off
/// (``SwiftUI/View/agentCommandGroups(off:)``), and no verb that the target
/// does not register (``AgentCommandTarget/registers(_:)``), such as Stop of
/// a read-only session. Leave Composer is the one exception to the groups:
/// it is how the text input is left, so it stays while its group is off.
///
/// The scope of the editor is `agentControl:prompt-editor` in a thread, the
/// scope of a host around the composer, or the own scope of the composer
/// with no agent command scope (``AgentScopeKind/composer``). The commands
/// act on the target of the agent command scope, or on the own target of
/// the composer.
enum ComposerCommandRegistration {
  /// The id of the drill-out of EditorKit, which Leave Composer runs when
  /// the window has it.
  static let drillOutID: CommandID = "nav.drillOut"

  /// Registers the commands and the keys of the composer at `path`.
  ///
  /// A second call for the same path replaces the first: each definition and
  /// each binding has the id of its command as its source. A verb that the
  /// call does not register loses its definition and its keys at `path`, so
  /// a group that a later call turns off goes away.
  ///
  /// - Parameters:
  ///   - target: The target that the commands act on.
  ///   - path: The path of the scope of the editor of the composer.
  ///   - registry: The registry to register into.
  ///   - groupsOff: The groups whose verbs the call does not register.
  ///   - attachments: The attachment list of the composer, for Attach
  ///     Files… and Paste as Attachment, or `nil` for no attachment
  ///     commands. The two commands go with Send Message: the group
  ///     ``AgentCommandGroup/compose``.
  static func register(
    _ target: AgentCommandTarget, at path: FocusPath, into registry: inout CommandRegistry,
    groupsOff: Set<AgentCommandGroup> = [], attachments: ComposerAttachments? = nil
  ) {
    let isBound = { (verb: AgentCommandVerb) in target.registers(verb) && !groupsOff.contains(verb.group) }
    deregister(at: path, from: &registry)
    if isBound(.sendNow) {
      registerSendNow(target, at: path, into: &registry)
    }
    if isBound(.cancel) {
      registry.register(AgentCommand.definition(of: .cancel, for: target, key: StandardChords.stop), at: path)
    }
    // Leave Composer is how the text input is left (D137 (d)), not a verb
    // of a group: a group that the host turns off never gives Escape to Stop.
    if target.registers(.leaveComposer) {
      registry.register(AgentCommand.definition(of: .leaveComposer, for: target, key: nil), at: path)
      bindEscape(at: path, into: &registry)
    }
    if isBound(.send) {
      for definition in attachments.map(ComposerAttachmentCommands.definitions(for:)) ?? [] {
        registry.register(definition, at: path)
        if definition.id == .pasteAttachment { bindPasteRole(to: definition, at: path, into: &registry) }
      }
      registry.bindDefaultAction(
        AgentCommand.definition(of: .send, for: target, key: nil), at: path, takesReturnInFields: true)
    }
  }

  /// Removes what ``register(_:at:into:groupsOff:)`` wrote at `path`.
  ///
  /// `CommandRegistry.unregister` removes the keys of each command too, and
  /// the Escape binding has the id of Leave Composer as its source.
  ///
  /// - Parameters:
  ///   - path: The path of the scope of the editor of the composer.
  ///   - registry: The registry to remove the commands from.
  static func deregister(at path: FocusPath, from registry: inout CommandRegistry) {
    registry.unbindDefaultAction(AgentCommandVerb.send.id, at: path)
    registry.unregister(AgentCommandVerb.sendNow.id, at: path)
    registry.unregister(AgentCommandVerb.cancel.id, at: path)
    registry.unregister(AgentCommandVerb.leaveComposer.id, at: path)
    registry.unregister(.attachFiles, at: path)
    registry.unregister(.pasteAttachment, at: path)
    registry.unbind(.paste, at: path)
  }

  /// Binds the Paste role (`std.paste`, Command-V and Edit > Paste) at `path`
  /// to Paste as Attachment. While a file or an image is on the pasteboard,
  /// the command takes the role before the paste of the editor, as Mail does;
  /// while it is not, the command is unavailable and the editor pastes its
  /// text (`takesRoleFromInnerBindings`: the editor claims Paste at its own
  /// scope, and a claim that is unavailable would stop the walk).
  ///
  /// - Parameters:
  ///   - definition: The definition of Paste as Attachment.
  ///   - path: The path of the scope of the editor of the composer.
  ///   - registry: The registry to bind in.
  private static func bindPasteRole(
    to definition: CommandDefinition, at path: FocusPath, into registry: inout CommandRegistry
  ) {
    registry.bind(
      .paste,
      to: RoleBinding(policy: .offers, takesRoleFromInnerBindings: true, make: definition.make),
      at: path)
  }

  /// Registers Send Now at `path`, with Command-Return in each keymap mode
  /// where the default action binds Return, so its binding comes before the
  /// Command-Return binding of the default action in each layer.
  ///
  /// - Parameters:
  ///   - target: The target that the command acts on.
  ///   - path: The path of the scope.
  ///   - registry: The registry to register into.
  private static func registerSendNow(
    _ target: AgentCommandTarget, at path: FocusPath, into registry: inout CommandRegistry
  ) {
    let chord = StandardChords.submitNow
    registry.register(AgentCommand.definition(of: .sendNow, for: target, key: chord), at: path)
    for mode in StandardChords.defaultActionKeys.keys where mode != .cua {
      AgentCommandRegistration.bindSecondaryKeys(
        [chord], to: AgentCommandVerb.sendNow.id, group: nil, at: path, into: &registry, mode: mode)
    }
  }

  /// Binds Escape to Leave Composer at `path`, for a focus in the text
  /// input of the scope. The source of the binding is the id of Leave
  /// Composer, so its next registration at `path` removes it.
  ///
  /// - Parameters:
  ///   - path: The path of the scope.
  ///   - registry: The registry to bind into.
  private static func bindEscape(at path: FocusPath, into registry: inout CommandRegistry) {
    registry.bindKey(
      StandardChords.leave.asSequence, to: .command(AgentCommandVerb.leaveComposer.id), mode: .cua,
      at: path, when: { context in !isInNestedControl(context) }, source: AgentCommandVerb.leaveComposer.id)
  }

  /// Tells if the focus of `context` is in a control scope inside the scope
  /// that binds the key, such as a button of the accessory row in the scope
  /// of a host.
  ///
  /// - Parameter context: The context of the key, folded at the focus.
  /// - Returns: `true` when a segment of the focused path below the scope of
  ///   the binding is a control scope (``AgentScopeKind/control``).
  nonisolated static func isInNestedControl(_ context: CommandContext) -> Bool {
    context.path.segments.dropFirst(context.handlingScope.segments.count).contains {
      $0.kind == AgentScopeKind.control
    }
  }
}
