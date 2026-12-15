import EditorCommands
import EditorCommandsUI
import Foundation

/// The actions on an attached file as EditorKit commands (AVK-11, D108).
///
/// The scope of each attachment chip, image, artifact file and attachment
/// inspector (`agentAttachment:<id>`, see ``AgentScopeKind/attachment``)
/// registers one command for each verb at its own path. A command reads the
/// files that it acts on with `@FromSelection`: the ``Attachment`` of its
/// scope, or every selected file when the scope is the view of a selected
/// file (card ^zsr2pbf, ``AttachmentCommandFiles``). Each block of an
/// inspector is the scope of its own file, so its commands act on that file
/// alone. Thus the buttons of the inspector, the context menu of the
/// attachment, the keys and the command palette run the same command on
/// the same files.
///
/// Each verb is in the group ``AgentCommandGroup/attachment``, in the File
/// menu and in the context menu of the attachment. Copy has no row in the
/// File menu: Edit > Copy runs it. The verbs have the standard Mac keys
/// (``AgentAttachmentVerb/key``): Open is Command-O and Command-Down Arrow,
/// Reveal in Finder is Shift-Command-R, Quick Look is Command-Y, Save is
/// Shift-Command-S and Inspect is Command-I. Share has no key. Quick Look and
/// Copy run a standard role (``AgentAttachmentVerb/role``): Command-Y runs
/// `std.quickLook`, and Edit > Copy (Command-C) runs `std.copy`, so each
/// finds the attachment that has the focus (card ^twkd2yt). Space stays
/// Press: it is no Quick Look key here. A verb is available only when it can
/// run on each of its files: a file URL must point to a file that exists,
/// and Reveal in Finder, Quick Look, Save and Inspect need a local file.
///
/// Inspect runs at the scope, not on the service: it writes the files to the
/// inspector selection of the view (D191), so the files show in the
/// inspector of the host (``AttachmentInspectorMode/host(_:)``) or in the
/// built-in inspector. It is not available where no inspector gets the
/// selection, such as in a block of an inspector.
public nonisolated enum AgentAttachmentVerb: String, CaseIterable, Sendable {
  /// Opens the file in its default application.
  case openAttachment

  /// Shows the file in the Finder.
  case revealAttachment

  /// Shows the file in the Quick Look panel, or closes the panel when it
  /// shows the file (card ^twkd2yt).
  case quickLookAttachment

  /// Shares the file with the share picker of the system.
  case shareAttachment

  /// Saves a copy of the file.
  case saveAttachment

  /// Shows the file in the inspector: writes it to the inspector selection
  /// (D191).
  case inspectAttachment

  /// Copies the file URL to the pasteboard, so a paste in the Finder or in
  /// Mail gives the file (card ^twkd2yt).
  case copyAttachment

  /// The group of the File menu that holds the verbs.
  static let menuGroup = "agentAttachment"

  /// The group of the context menu that holds the verbs.
  static let contextMenuGroup = 0

  /// The command id of the verb, `agent.<verb>`.
  public var id: CommandID {
    CommandID(AgentCommandVerb.idPrefix + rawValue)
  }

  /// The title that the buttons, the menus and the palette show. Share…
  /// and Save… open a picker or a panel, so their titles end in an ellipsis
  /// (HIG Menus: "Append an ellipsis to a menu item’s label when the action
  /// requires more information before it can complete").
  public var title: String {
    switch self {
    case .openAttachment: String(localized: "Open", bundle: .module)
    case .revealAttachment: String(localized: "Reveal in Finder", bundle: .module)
    case .quickLookAttachment: String(localized: "Quick Look", bundle: .module)
    case .shareAttachment: String(localized: "Share…", bundle: .module)
    case .saveAttachment: String(localized: "Save…", bundle: .module)
    case .inspectAttachment: String(localized: "Inspect", bundle: .module)
    case .copyAttachment: String(localized: "Copy", bundle: .module)
    }
  }

  /// The short title that the button of the verb shows, with ``title`` as
  /// its tooltip, or `nil` for a button that shows ``title``. Reveal in
  /// Finder, the longest title of the action row, shows "Reveal".
  public var buttonTitle: String? {
    switch self {
    case .revealAttachment: String(localized: "Reveal", bundle: .module)
    case .openAttachment, .quickLookAttachment, .shareAttachment, .saveAttachment, .inspectAttachment,
      .copyAttachment:
      nil
    }
  }

  /// The SF Symbol of the verb.
  public var icon: String {
    switch self {
    case .openAttachment: AgentSymbol.open
    case .revealAttachment: AgentSymbol.folder
    case .quickLookAttachment: AgentSymbol.quickLook
    case .shareAttachment: AgentSymbol.share
    case .saveAttachment: AgentSymbol.save
    case .inspectAttachment: AgentSymbol.inspectFile
    case .copyAttachment: AgentSymbol.copy
    }
  }

  /// The key of the verb that a menu shows, or `nil`: the standard Mac key
  /// of the verb (decision of the user, 2026-12-07). Quick Look is
  /// Command-Y, the Quick Look key of the Finder File menu, and not Space,
  /// which stays Press (card ^twkd2yt). Share has no key, and Copy has the
  /// Command-C of the Edit menu through its role (``role``).
  public var key: KeyChord? {
    switch self {
    case .openAttachment: AgentKeymap.open
    case .revealAttachment: AgentKeymap.revealInFinder
    case .quickLookAttachment: StandardChords.quickLook
    case .shareAttachment, .copyAttachment: nil
    case .saveAttachment: AgentKeymap.save
    case .inspectAttachment: StandardChords.inspect
    }
  }

  /// The standard role that runs the verb at the focused attachment, or
  /// `nil` for a verb that its own key runs. The scope binds the role to the
  /// verb, and the key of the verb to the role: Command-Y runs
  /// `std.quickLook`, and Edit > Copy runs `std.copy`.
  var role: StandardRole? {
    switch self {
    case .quickLookAttachment: .quickLook
    case .copyAttachment: .copy
    case .openAttachment, .revealAttachment, .shareAttachment, .saveAttachment, .inspectAttachment: nil
    }
  }

  /// The keys of the verb after ``key``, which no menu shows: Command-Down
  /// Arrow for Open, as the Finder opens the selected item.
  var secondaryKeys: [KeyChord] {
    self == .openAttachment ? [StandardChords.open] : []
  }

  /// The group of the verb: ``AgentCommandGroup/attachment``.
  public var group: AgentCommandGroup {
    .attachment
  }

  /// The place of the verb in the File menu (AVK-1), or `nil` for Copy,
  /// which the Copy row of the Edit menu runs.
  public var menu: MenuPlacement? {
    self == .copyAttachment ? nil : MenuPlacement(path: .file, group: Self.menuGroup, order: order)
  }

  /// The place of the verb in the context menu of an attachment (AVK-1).
  public var contextMenu: ContextMenuPlacement {
    ContextMenuPlacement(group: Self.contextMenuGroup, order: order)
  }

  /// The sort order of the verb in its menu group: the place of the verb in
  /// `allCases`. The cases are in the order of the buttons.
  private var order: Double {
    Double(Self.allCases.firstIndex(of: self) ?? Self.allCases.endIndex)
  }

  /// Tells if the verb needs a local file. Open, Share and Copy also work on
  /// a URL that is not a file.
  private var needsLocalFile: Bool {
    switch self {
    case .openAttachment, .shareAttachment, .copyAttachment: false
    case .revealAttachment, .quickLookAttachment, .saveAttachment, .inspectAttachment: true
    }
  }

  /// Tells if the verb can run on `attachment`, with the reason when it
  /// cannot.
  ///
  /// The buttons of ``AttachmentActions`` and the command read the same
  /// rule.
  ///
  /// - Parameter attachment: The attachment of the scope.
  /// - Returns: `.unavailable` when a file URL points to no file, or when the
  ///   verb needs a local file and the URL is not a file URL.
  func availability(for attachment: Attachment) -> Availability {
    let url = attachment.url
    guard !url.isFileURL || FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) else {
      return .unavailable(reason: String(localized: "The file does not exist.", bundle: .module))
    }
    guard url.isFileURL || !needsLocalFile else {
      return .unavailable(reason: String(localized: "The attachment is not a local file.", bundle: .module))
    }
    return .available
  }
}

// MARK: - Command

/// One command of an attachment scope: an action and the target of its
/// scope.
///
/// The command is a value, as EditorKit requires. It holds its target
/// weakly, so a registry that outlives the view does not keep the target.
/// The command reads its files with `@FromSelection`, with EditorKit's
/// Finder rule: the selected files that the scope of a selected file gives
/// the context (``AgentAttachmentTarget/contributeSelection(to:)``), or the
/// ``Attachment`` of the clicked or the focused attachment scope alone. Its
/// ``Action`` decides at the target whether it can run and what a run does:
/// an ``AgentAttachmentVerb`` runs on the files with the service of the
/// target, and an ``AgentFileSelectionVerb`` runs the select action of the
/// target.
nonisolated struct AgentAttachmentCommand: EditorCommands.Command {
  /// What one command of an attachment scope is and does: its id, its title
  /// and places, its availability and its run at the live target of the
  /// scope, with the files of the command.
  struct Action: Sendable {
    /// The command id.
    let id: CommandID

    /// The title that the menus and the palette show.
    let title: String

    /// The short title that a button of the command shows, or `nil` for a
    /// button that shows ``title``.
    var buttonTitle: String?

    /// The SF Symbol of the command, or `nil`.
    var icon: String?

    /// The place of the command in the File menu, or `nil` for none.
    var menu: MenuPlacement?

    /// The place of the command in the context menu, or `nil` for none.
    var contextMenu: ContextMenuPlacement?

    /// The CUA key of the command, or `nil` for no key.
    var key: KeyChord?

    /// The standard role that the key of the command runs, or `nil`.
    var role: StandardRole?

    /// Whether the command can run at the target, with the files of the
    /// command, in order.
    let availability: @MainActor @Sendable (AgentAttachmentTarget, [Attachment]) -> Availability

    /// Runs the command at the target, with the files of the command, in
    /// order. Returns `false` when the run declines.
    let run: @MainActor @Sendable (AgentAttachmentTarget, [Attachment]) -> Bool

    /// The presentation of the command in the surfaces of EditorKit: the
    /// id, the titles, the icon, the menu and the context menu.
    var presentation: AgentCommandPresentation {
      AgentCommandPresentation(
        id: id, title: title, buttonTitle: buttonTitle, icon: icon, menu: menu,
        contextMenu: contextMenu, key: key, role: role)
    }
  }

  /// The action of the command.
  let action: Action

  /// The target of the scope that registered the command.
  weak let target: AgentAttachmentTarget?

  /// The files of the command, in order: every selected file in transcript
  /// order on a selected file, otherwise the file of the clicked or the
  /// focused attachment scope alone, or none.
  @FromSelection(kind: AgentScopeKind.attachment) var attachments: [Attachment]

  /// Makes the command of `action` for `target`.
  ///
  /// - Parameters:
  ///   - action: The action of the command.
  ///   - target: The target of the scope, or `nil`.
  init(action: Action, target: AgentAttachmentTarget?) {
    self.action = action
    self.target = target
  }

  var id: CommandID { action.id }

  var title: String { action.title }

  /// Tells if the action can run at the target of the scope, with the files
  /// of the command.
  ///
  /// A command with a key is also not available while a text input in its
  /// scope has the focus (``TextInputFocus/availability(in:editingPath:)``).
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: The availability.
  func availability(in context: CommandContext) -> Availability {
    CommandTargetAccess.availability(at: target, unavailable: .attachmentNotShown) { target in
      TextInputFocus.gate(
        action.availability(target, attachments), hasKey: action.key != nil, in: context.handlingScope,
        editingPath: target.textInputPath)
    }
  }

  /// Runs the action at the target of the scope. With no target, the run
  /// declines.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: `true` when the action ran.
  func run(in context: CommandContext) -> Bool {
    CommandTargetAccess.run(at: target) { action.run($0, attachments) }
  }

  /// The EditorKit definition of `action` for `target`, from the
  /// presentation of the action (``Action/presentation``).
  ///
  /// A non-`nil` `key` replaces the key of the presentation, so the keymap
  /// of the definition binds it. It is in the definition only, not in the
  /// action: ``Action/key`` also makes the command unavailable while a text
  /// input in its scope has the focus, and `key` does not. A file view
  /// binds its click chords so (``AgentFileSelectionVerb``).
  ///
  /// - Parameters:
  ///   - action: The action.
  ///   - target: The target of the scope.
  ///   - key: The CUA key of the definition in place of the key of the
  ///     action, or `nil` for the key of the action. The default is `nil`.
  /// - Returns: The definition.
  static func definition(
    of action: Action, for target: AgentAttachmentTarget, key: KeyChord? = nil
  ) -> CommandDefinition {
    var presentation = action.presentation
    if let key { presentation.key = key }
    return CommandDefinition(presentation, target: target) { target, _ in
      AgentAttachmentCommand(action: action, target: target)
    }
  }
}

extension AgentAttachmentVerb {
  /// The command action of the verb: it runs on the files of the command
  /// with the service of the target. Inspect runs the inspect action of the
  /// target (``AgentAttachmentTarget/inspect``).
  ///
  /// The run declines where the command cannot run, the same checks as the
  /// availability: a key then goes on to the next binding of its chord
  /// (EditorKit ^jaxzzkn). A run that reaches the service handles the
  /// invocation, also when the service cannot start the action (the
  /// ``AttachmentPresenter`` shows the failure to the person and logs it):
  /// the user aimed the key at these files, so the key does not go on to
  /// another command of the chord (^zb5td6w).
  var action: AgentAttachmentCommand.Action {
    if self == .inspectAttachment { return inspectAction }
    return AgentAttachmentCommand.Action(
      id: id, title: title, buttonTitle: buttonTitle, icon: icon, menu: menu, contextMenu: contextMenu, key: key,
      role: role,
      availability: { [self] target, attachments in
        target.service == nil ? .attachmentNotShown : availability(for: attachments)
      },
      run: { [self] target, attachments in
        guard let service = target.service, availability(for: attachments).isAvailable else { return false }
        _ = service.run(self, on: attachments)
        return true
      })
  }

  /// The command action of Inspect: it writes the files of the command to
  /// the inspector selection with the inspect action of the target.
  private var inspectAction: AgentAttachmentCommand.Action {
    AgentAttachmentCommand.Action(
      id: id, title: title, buttonTitle: buttonTitle, icon: icon, menu: menu, contextMenu: contextMenu, key: key,
      availability: { [self] target, attachments in
        target.inspect == nil ? .noInspector : availability(for: attachments)
      },
      run: { [self] target, attachments in
        guard let inspect = target.inspect, availability(for: attachments).isAvailable else { return false }
        inspect(attachments)
        return true
      })
  }

  /// Tells if the verb can run on each of `attachments`, with the reason of
  /// the first file that it cannot run on.
  ///
  /// - Parameter attachments: The files of the command, in order.
  /// - Returns: `.unavailable` with no file, or with the reason of
  ///   ``availability(for:)`` for the first file that the verb cannot run
  ///   on; otherwise `.available`.
  func availability(for attachments: [Attachment]) -> Availability {
    guard !attachments.isEmpty else { return .attachmentNotShown }
    return attachments.lazy.map(availability(for:)).first { !$0.isAvailable } ?? .available
  }
}

// MARK: - Target

/// The live objects of one attachment scope.
///
/// The mount of an ``AgentAttachmentScope`` keeps the service current. The
/// buttons of ``AttachmentActions`` are the command buttons of the verbs at
/// the path of the scope, so that a button, the context menu and the palette
/// run the same command.
@MainActor
final class AgentAttachmentTarget {
  /// The service that runs the verbs, or `nil` before the mount gives one.
  var service: (any AttachmentFileService)?

  /// The action that changes the file selection for a press on the file
  /// view of the scope, which the ``AgentFileSelectionVerb`` commands run,
  /// or `nil` when the view selects no file.
  var select: ((AttachmentSelectionChange) -> Void)?

  /// Reads the files of the selection that a command at the scope acts on
  /// (``AttachmentCommandFiles``): every selected file, in transcript order,
  /// when the file of the scope is selected, and none when it is not. `nil`
  /// when the view of the scope selects no file, such as a block of an
  /// ``AttachmentInspector``.
  var selection: (() -> [Attachment])?

  /// Writes files to the inspector selection of the view, for the command
  /// Inspect, or `nil` when no inspector gets the selection of the view.
  var inspect: (([Attachment]) -> Void)?

  /// Gives the path of the scope of the text input that has the focus of the
  /// window of the scope, or `nil` when no text input has the focus.
  var textInputPath: @MainActor () -> FocusPath? = { nil }

  /// Makes a target with no service, no select action and no selection.
  init() {}

  /// Writes the selected files into the context of the scope, as the board
  /// of KanbanViewKit writes its selected cards, so each command reads them
  /// with `@FromSelection(kind: AgentScopeKind.attachment)`.
  ///
  /// The selection is the segment of each file, in transcript order, and
  /// the subject of each segment is its file: a selected file in another
  /// row has no scope on the path of the command. When the file of the scope
  /// is not selected, the function writes nothing, so a command acts on that
  /// file alone. The registry folds the context on the main actor.
  ///
  /// - Parameter context: The context of the scope.
  nonisolated func contributeSelection(to context: inout CommandContext) {
    let files = MainActor.assumeIsolated { selection?() ?? [] }
    guard !files.isEmpty else { return }
    let segments = files.map { AgentScopeKind.attachment($0.id) }
    for (segment, file) in zip(segments, files) {
      context.contributeSubject(segment, file)
    }
    context.selection = segments
  }
}

nonisolated extension Availability {
  /// The availability of Inspect where no inspector gets the selection of
  /// the view.
  static var noInspector: Availability {
    .unavailable(reason: String(localized: "No inspector shows the file here.", bundle: .module))
  }

  /// The availability of an attachment command whose scope shows no
  /// attachment, or whose target is gone.
  static var attachmentNotShown: Availability {
    .unavailable(reason: String(localized: "The attachment is not shown.", bundle: .module))
  }
}

// MARK: - Registration

/// Registers and removes the attachment commands of a scope in a registry.
///
/// The mount of a scope and the headless tests use the same calls.
enum AgentAttachmentRegistration {
  /// Registers the scope node and one command for each verb of `target` at
  /// `path`. The `.host` part of the node gives the selected files of the
  /// target to the context (``AgentAttachmentTarget/contributeSelection(to:)``).
  ///
  /// The call does not register a verb of a group in `groupsOff`, and it
  /// unregisters a verb that an earlier call registered, with the same rule
  /// as the thread verbs (``AgentCommandRegistration``).
  ///
  /// - Parameters:
  ///   - target: The target of the scope.
  ///   - path: The path of the scope.
  ///   - registry: The registry to register into.
  ///   - groupsOff: The groups whose verbs the call does not register.
  ///   - selects: Whether the file view of the scope selects its file, so
  ///     the call registers the ``AgentFileSelectionVerb`` commands too. A
  ///     call without them unregisters them. No group turns them off: they
  ///     are the bound clicks of the view, which no menu shows.
  static func register(
    _ target: AgentAttachmentTarget, at path: FocusPath, into registry: inout CommandRegistry,
    groupsOff: Set<AgentCommandGroup> = [], selects: Bool = false
  ) {
    let definitions = AgentAttachmentVerb.allCases.map { verb in
      AgentCommandRegistration.GroupedDefinition(
        group: verb.group, definition: AgentAttachmentCommand.definition(of: verb.action, for: target))
    }
    AgentCommandRegistration.register(
      definitions, at: path, into: &registry, groupsOff: groupsOff,
      contribution: { [weak target] in target?.contributeSelection(to: &$0) })
    bindRoles(of: target, at: path, into: &registry, groupsOff: groupsOff)
    for verb in AgentAttachmentVerb.allCases {
      AgentCommandRegistration.bindSecondaryKeys(
        verb.secondaryKeys, to: verb.id, group: verb.group, at: path, into: &registry, groupsOff: groupsOff)
    }
    for verb in AgentFileSelectionVerb.allCases {
      if selects {
        registry.register(verb.definition(for: target), at: path)
        AgentCommandRegistration.bindSecondaryKeys(
          verb.otherClickChords, to: verb.id, group: nil, at: path, into: &registry)
      } else {
        registry.unregister(verb.id, at: path)
      }
    }
  }

  /// Binds the role of each verb with a role (``AgentAttachmentVerb/role``)
  /// to the command of the verb at `path`, or removes the role there when
  /// the group of the verb is off.
  ///
  /// Each binding offers the role (`ClaimPolicy.offers`): where the verb
  /// cannot run, such as Copy of a file that is gone, the role goes on to the
  /// scope around the attachment, such as Copy Message. The registration of
  /// the definition binds the key of the verb to the role
  /// (`CommandRegistry.registerWithKeys(_:at:)`).
  ///
  /// - Parameters:
  ///   - target: The target of the scope.
  ///   - path: The path of the scope.
  ///   - registry: The registry to bind into.
  ///   - groupsOff: The groups whose verbs get no role.
  private static func bindRoles(
    of target: AgentAttachmentTarget, at path: FocusPath, into registry: inout CommandRegistry,
    groupsOff: Set<AgentCommandGroup>
  ) {
    for verb in AgentAttachmentVerb.allCases {
      guard let role = verb.role else { continue }
      guard !groupsOff.contains(verb.group) else {
        registry.unbind(role, at: path)
        continue
      }
      let action = verb.action
      let binding = RoleBinding(policy: .offers) { [weak target] _ in
        AgentAttachmentCommand(action: action, target: target)
      }
      registry.bind(role, to: binding, at: path)
    }
  }

  /// Removes each attachment command and each file selection command at
  /// `path`, each role of the verbs, and the `.host` part of the node that
  /// ``register(_:at:into:groupsOff:selects:)`` wrote.
  ///
  /// The `.scope` part of the node stays: the beacon of the scope removes it
  /// when its view goes away.
  ///
  /// - Parameters:
  ///   - path: The path of the scope.
  ///   - registry: The registry to remove the commands from.
  static func deregister(at path: FocusPath, from registry: inout CommandRegistry) {
    for role in AgentAttachmentVerb.allCases.compactMap(\.role) {
      registry.unbind(role, at: path)
    }
    let ids = AgentAttachmentVerb.allCases.map(\.id) + AgentFileSelectionVerb.allCases.map(\.id)
    AgentCommandRegistration.deregister(ids, at: path, from: &registry)
  }
}
