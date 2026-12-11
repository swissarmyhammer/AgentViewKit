import EditorCommands
import EditorCommandsUI
import EditorSwiftUI
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

// The commands of a permission card, and then the keys that the keymap binds
// to them (TestudoApp decisions D137, D255, D258 and D259; cards ^rg5d8st,
// ^a5z7k8t and ^y9b0k3f).
//
// Each choice of the card is a command. The answer commands are verbs
// (`AgentCommandVerb`) of the group `control`:
//
// - Approve Request (`agent.approvePending`): the `allow_once` option.
// - Approve Always (`agent.approveAlways`): the `allow_always` option.
// - Approve and Switch to Auto Mode (`agent.approveAndSwitchToAuto`): the
//   `allow_once` option, then the `mode` config option set to auto mode.
// - Reject Request (`agent.rejectPending`): the `reject_once` option, with
//   no comment.
// - Reject Always (`agent.rejectAlways`): the `reject_always` option.
//
// The session scope registers them in their group, so the Session menu and
// the palette run them also with no card on screen. A card that shows must
// stay answerable, so the card also registers each of them at its own scope
// (`agentRequest:<id>`), whatever groups the host turns off, as the composer
// keeps Leave Composer. While the host turns off `control`, these
// registrations have no place in the menu bar or the context menu.
//
// Each option button of the card stands in a scope of its own
// (`agentPermissionOption:<optionId>`) that writes its option to the context
// (`CommandContext.permissionOption`). Thus the button runs the command of
// the kind of its option on that option, and it shows the name that the
// agent gives the option. The button of an option of a kind that the kit does
// not know runs Select Answer (`agent.selectPermissionOption`), with a
// neutral symbol: it selects the option of its button.
//
// The card binds more commands at its own scope, in the same mount
// (`PermissionCommandsMount`):
//
// - Cancel Request (`edit.cancel`, the one standard Cancel command of
//   EditorKit). It cancels the request (outcome `cancelled`).
// - Reject with Comment… (`agent.rejectWithComment`). It shows the comment
//   row and moves the focus into its field. It is available while the request
//   has a `reject_once` option.
// - Show Terminal or Hide Terminal (`agent.toggleTerminal`). It shows or
//   hides the terminal of a command subject. It is available while the card
//   shows a terminal link.
//
// The comment row has a scope of its own (`agentPermissionComment:<id>`).
// There, Reject with Comment (`agent.rejectWithComment`, with no ellipsis)
// rejects the request with the text of the field: it runs Reject Request with
// the comment in its payload.
//
// The keymap:
//
// - The card has NO default action (D259): a permission request is a choice
//   that a person must read before it acts. HIG Alerts: "If you want to
//   encourage people to read an alert and not just automatically press Return
//   to dismiss it, avoid making any button the default button." Return on the
//   card runs nothing of the card. Return on a focused button runs the Press
//   command of that button (EditorKit `control.press`), as Space does.
// - Reject with Comment is the default action of the comment row, with
//   `takesReturnInFields`, so Return and Command-Return in the field run it.
// - Esc is Cancel Edit while an edit of the field is in progress, and with no
//   edit it goes on to Cancel Request. No text of the HIG makes Esc reject a
//   request that waits, so Esc stays Cancel.
// - The answer commands, Reject with Comment… and Show Terminal have no key.
//
// A card binds its commands only at the scope of its own card: the nearest
// enclosing scope must end with the segment of the card. Out of an agent
// command scope, the card binds nothing, and its buttons run their actions
// directly.

extension CommandID {
  /// `agent.rejectWithComment`: Reject with Comment… at the scope of a
  /// permission card shows its comment row. Reject with Comment at the scope
  /// of the comment row rejects the request with the comment.
  static let rejectWithComment = CommandID(AgentCommandVerb.idPrefix + "rejectWithComment")

  /// `agent.toggleTerminal`: Show Terminal or Hide Terminal. Shows or hides
  /// the terminal of the command subject of a permission card.
  static let toggleTerminal = CommandID(AgentCommandVerb.idPrefix + "toggleTerminal")

  /// `agent.selectPermissionOption`: Select Answer. Selects the option of an
  /// option button of a kind that the kit does not know. It is available
  /// only in the scope of such a button.
  static let selectPermissionOption = CommandID(AgentCommandVerb.idPrefix + "selectPermissionOption")
}

/// One option of a permission request, as the scope of its button writes it
/// to the context of the commands.
nonisolated struct PermissionOptionChoice: Sendable, Equatable {
  /// The `optionId` of the option.
  let id: PermissionOptionId

  /// The name that the agent gives the option.
  let name: String

  /// The command that the button of the option runs
  /// (``PermissionPresentation/answerCommand(for:)``).
  let command: CommandID

  /// The choice of an ACP option.
  ///
  /// - Parameter option: The ACP option.
  init(_ option: FoundationModelsACP.PermissionOption) {
    id = option.optionId
    name = option.name
    command = PermissionPresentation.answerCommand(for: option.kind)
  }
}

/// The context key of the permission option of an option button.
private nonisolated struct PermissionOptionKey: CommandContextKey {
  static let defaultValue: PermissionOptionChoice? = nil
}

extension CommandContext {
  /// The option of the option button of a ``PermissionView`` whose scope
  /// holds the folded path, or `nil` when the path is in no such scope.
  ///
  /// The scope of the button (`agentPermissionOption:<optionId>`) writes it.
  /// The command of the button (``PermissionOptionChoice/command``) selects
  /// it, and its button shows its name. Each other command in that scope, such
  /// as Approve Request from the Session menu while the Approve Always
  /// button has the focus, does not read it.
  nonisolated var permissionOption: PermissionOptionChoice? {
    get { self[PermissionOptionKey.self] }
    set { self[PermissionOptionKey.self] = newValue }
  }
}

nonisolated extension AgentScopeKind {
  /// The kind of the scope of an option button of a permission card.
  static let permissionOption = "agentPermissionOption"

  /// The kind of the scope of the comment row of a permission card.
  static let permissionComment = "agentPermissionComment"

  /// The segment of the scope of an option button of a permission card.
  ///
  /// - Parameter id: The `optionId` of the option.
  /// - Returns: The segment `agentPermissionOption:<optionId>`.
  static func permissionOption(_ id: PermissionOptionId) -> FocusSegment {
    FocusSegment(kind: permissionOption, id: id.rawValue)
  }

  /// The segment of the scope of the comment row of a permission card.
  ///
  /// - Parameter id: The local id of the pending request of the card.
  /// - Returns: The segment `agentPermissionComment:<uuidString>`.
  static func permissionComment(_ id: PendingPermissionRequest.ID) -> FocusSegment {
    FocusSegment(kind: permissionComment, id: id.uuidString)
  }
}

nonisolated extension PermissionPresentation {
  /// The command that the button of an option of `kind` runs.
  ///
  /// - Parameter kind: The kind of the option.
  /// - Returns: The id of the verb whose ``AgentCommandVerb/permissionKind``
  ///   is `kind`, or Select Answer (`agent.selectPermissionOption`) for a kind
  ///   that the kit does not know.
  static func answerCommand(for kind: PermissionOptionKind) -> CommandID {
    switch kind {
    case .allowOnce: AgentCommandVerb.approvePending.id
    case .allowAlways: AgentCommandVerb.approveAlways.id
    case .rejectOnce: AgentCommandVerb.rejectPending.id
    case .rejectAlways: AgentCommandVerb.rejectAlways.id
    case .unknown: .selectPermissionOption
    }
  }
}

extension SessionModel {
  /// Selects the `allow_once` option of a pending permission request, and
  /// then sets the `mode` config option to auto mode. This is the order of
  /// `Docs/decisions/permission-ux.md`. Both requests start in this step.
  ///
  /// Approve and Switch to Auto Mode (`agent.approveAndSwitchToAuto`) and the
  /// button of a ``PermissionView`` out of an agent command scope call it.
  ///
  /// - Parameters:
  ///   - id: The local id of the pending request.
  ///   - option: The id of the `allow_once` option.
  ///   - modeOption: The option that
  ///     ``PermissionPresentation/autoModeOption(in:)`` gives.
  ///   - report: The report that gets the method of each request in the same
  ///     step, or `nil`.
  func startApproveAndSwitchToAuto(
    _ id: PendingPermissionRequest.ID, option: PermissionOptionId, modeOption: SessionConfigOption,
    reporting report: ObservationReport<String>?
  ) {
    startSelectPermission(id, option: option, reporting: report)
    startSetConfigOption(modeOption.configId, to: PermissionPresentation.autoModeValue, reporting: report)
  }
}

// MARK: - The card commands

/// The titles of the commands that a permission card binds.
private nonisolated enum PermissionCommandTitle {
  /// The title of Reject with Comment… at the scope of the card. The
  /// ellipsis tells that the command asks for more input (HIG Menus).
  static var rejectWithCommentOpener: String {
    String(localized: "Reject with Comment…", bundle: .module)
  }

  /// The title of Reject with Comment at the scope of the comment row.
  static var rejectWithComment: String {
    String(localized: "Reject with Comment", bundle: .module)
  }

  /// The title of Select Answer.
  static var selectOption: String { String(localized: "Select Answer", bundle: .module) }

  /// The title of the terminal command while the terminal is hidden.
  static var showTerminal: String { String(localized: "Show Terminal", bundle: .module) }

  /// The title of the terminal command while the terminal shows.
  static var hideTerminal: String { String(localized: "Hide Terminal", bundle: .module) }

  /// The title of the terminal command.
  ///
  /// - Parameter showsTerminal: Whether the card shows its terminal.
  /// - Returns: Hide Terminal while the terminal shows, else Show Terminal.
  static func terminal(showsTerminal: Bool) -> String {
    showsTerminal ? hideTerminal : showTerminal
  }
}

nonisolated extension Availability {
  /// The availability of Reject with Comment while the request has no
  /// `reject_once` option.
  static var permissionCannotRejectWithComment: Availability {
    .unavailable(reason: String(localized: "The request has no Reject answer.", bundle: .module))
  }

  /// The availability of Select Answer out of the scope of an option button
  /// of a kind that the kit does not know.
  static var permissionNoOptionButton: Availability {
    .unavailable(reason: String(localized: "No answer is selected.", bundle: .module))
  }

  /// The availability of the terminal command while the card shows no
  /// terminal link.
  static var permissionHasNoTerminal: Availability {
    .unavailable(reason: String(localized: "The request has no terminal.", bundle: .module))
  }
}

extension CommandDefinition {
  /// The definition of Reject with Comment… (`agent.rejectWithComment`) at
  /// the scope of a permission card.
  ///
  /// - Parameters:
  ///   - inMenus: Whether the Session menu and the context menu of the card
  ///     show the command: `false` while the host turns off `control`.
  ///   - isAvailable: Tells if the request has a `reject_once` option.
  ///   - action: Shows the comment row, with the path of the card. It runs
  ///     on the main actor.
  /// - Returns: The definition, with no key.
  static func rejectWithCommentOpener(
    inMenus: Bool, isAvailable: @escaping @MainActor () -> Bool,
    _ action: @escaping @MainActor (FocusPath) -> Void
  ) -> CommandDefinition {
    permissionCardCommand(
      id: .rejectWithComment, title: { PermissionCommandTitle.rejectWithCommentOpener },
      icon: PermissionView.rejectWithCommentSymbol, order: inMenus ? PermissionSlot.rejectWithComment : nil,
      isAvailable: isAvailable, unavailable: .permissionCannotRejectWithComment, action: action)
  }

  /// The definition of Select Answer (`agent.selectPermissionOption`) at
  /// the scope of a permission card: the command of the button of an option
  /// of a kind that the kit does not know.
  ///
  /// The command reads the option of the scope of its button
  /// (`CommandContext.permissionOption`), and its button shows the name of
  /// that option and a neutral symbol. Out of such a scope it is not
  /// available.
  ///
  /// - Parameters:
  ///   - isPending: Tells if the request still waits.
  ///   - action: Selects the option with the id, with the path of the
  ///     invocation. It runs on the main actor.
  /// - Returns: The definition, with no key and no place in a menu.
  static func selectPermissionOption(
    isPending: @escaping @MainActor () -> Bool,
    _ action: @escaping @MainActor (FocusPath, PermissionOptionId) -> Void
  ) -> CommandDefinition {
    CommandDefinition(
      id: .selectPermissionOption, title: .static(PermissionCommandTitle.selectOption),
      buttonTitle: .templated { context in
        context.permissionOption?.name ?? PermissionCommandTitle.selectOption
      },
      icon: PermissionView.optionSymbol(for: .unknown("")),
      make: { _ in PermissionOptionCommand(isPending: isPending, action: action) })
  }

  /// The definition of Reject with Comment (`agent.rejectWithComment`) at
  /// the scope of the comment row of a permission card.
  ///
  /// - Parameters:
  ///   - inMenus: Whether the Session menu and the context menu show the
  ///     command: `false` while the host turns off `control`.
  ///   - isAvailable: Tells if the request has a `reject_once` option.
  ///   - action: Rejects the request with the comment, with the path of the
  ///     invocation. It runs on the main actor.
  /// - Returns: The definition, with no key of its own: the mount binds it as
  ///   the default action of the row.
  static func rejectWithComment(
    inMenus: Bool, isAvailable: @escaping @MainActor () -> Bool,
    _ action: @escaping @MainActor (FocusPath) -> Void
  ) -> CommandDefinition {
    permissionCardCommand(
      id: .rejectWithComment, title: { PermissionCommandTitle.rejectWithComment },
      icon: PermissionView.rejectWithCommentSymbol, order: inMenus ? PermissionSlot.rejectWithComment : nil,
      isAvailable: isAvailable, unavailable: .permissionCannotRejectWithComment, action: action)
  }

  /// The definition of Show Terminal or Hide Terminal
  /// (`agent.toggleTerminal`) at the scope of a permission card.
  ///
  /// - Parameters:
  ///   - isAvailable: Tells if the card shows a terminal link.
  ///   - showsTerminal: Tells if the card shows its terminal. The title reads
  ///     it.
  ///   - action: Shows or hides the terminal. It runs on the main actor.
  /// - Returns: The definition, with no key, and a row in the Session menu
  ///   and in the context menu of the card.
  static func toggleTerminal(
    isAvailable: @escaping @MainActor () -> Bool, showsTerminal: @escaping @MainActor () -> Bool,
    _ action: @escaping @MainActor () -> Void
  ) -> CommandDefinition {
    permissionCardCommand(
      id: .toggleTerminal, title: { PermissionCommandTitle.terminal(showsTerminal: showsTerminal()) },
      icon: PermissionView.terminalLinkSymbol,
      order: PermissionSlot.toggleTerminal, isAvailable: isAvailable, unavailable: .permissionHasNoTerminal
    ) { _ in action() }
  }

  /// A command of a permission card, in the request group of the Session
  /// menu and in the item group of the context menu of the card, or in no
  /// menu.
  ///
  /// - Parameters:
  ///   - id: The command id.
  ///   - title: Gives the title of the command. The menus, the palette and
  ///     the buttons read it each time they show the command.
  ///   - icon: The SF Symbol of the command.
  ///   - order: The order of the command in both menus (``PermissionSlot``),
  ///     or `nil` for no place in a menu.
  ///   - isAvailable: Tells if the command can run now.
  ///   - unavailable: The availability while the command cannot run.
  ///   - action: Runs the command with the path of the invocation.
  /// - Returns: The definition, with no key.
  private static func permissionCardCommand(
    id: CommandID, title: @escaping @MainActor () -> String, icon: String, order: Double?,
    isAvailable: @escaping @MainActor () -> Bool, unavailable: Availability,
    action: @escaping @MainActor (FocusPath) -> Void
  ) -> CommandDefinition {
    CommandDefinition(
      id: id, title: .templated { _ in MainActor.assumeIsolated { title() } }, icon: icon,
      menu: order.map { MenuPlacement(path: .session, group: PermissionSlot.menuGroup, order: $0) },
      contextMenu: order.map { ContextMenuPlacement(group: PermissionSlot.contextMenuGroup, order: $0) },
      make: { _ in
        PermissionCardCommand(
          id: id, titleText: title, isAvailable: isAvailable, unavailable: unavailable, action: action)
      }
    )
  }
}

/// The command value of a command that a permission card binds: it runs the
/// action of the card with the path of the invocation.
///
/// `Command.run(in:)` is a `nonisolated` requirement, so the run goes to the
/// main actor through `MainActor.assumeIsolated`, as the Cancel command of
/// EditorKit does.
nonisolated private struct PermissionCardCommand: EditorCommands.Command {
  /// The command id.
  let id: CommandID

  /// Gives the title of the command.
  let titleText: @MainActor () -> String

  /// Tells if the command can run now.
  let isAvailable: @MainActor () -> Bool

  /// The availability while the command cannot run.
  let unavailable: Availability

  /// Runs the command with the path of the invocation.
  let action: @MainActor (FocusPath) -> Void

  /// The title of the command, as its definition gives it.
  var title: String { MainActor.assumeIsolated { titleText() } }

  /// Available while ``isAvailable`` is `true`. Otherwise unavailable, so the
  /// offer of a default action does not take Return.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: The availability.
  func availability(in context: CommandContext) -> Availability {
    MainActor.assumeIsolated { isAvailable() } ? .available : unavailable
  }

  /// Runs the action with the path of the invocation.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: `true`: the action always handles the command.
  func run(in context: CommandContext) -> Bool {
    let path = context.path
    MainActor.assumeIsolated { action(path) }
    return true
  }
}

/// The command value of Select Answer: it selects the option of the scope of
/// its button, when that button runs Select Answer.
nonisolated private struct PermissionOptionCommand: EditorCommands.Command {
  /// Tells if the request still waits.
  let isPending: @MainActor () -> Bool

  /// Selects the option with the id, with the path of the invocation.
  let action: @MainActor (FocusPath, PermissionOptionId) -> Void

  /// The command id.
  var id: CommandID { .selectPermissionOption }

  /// The title of the command.
  var title: String { PermissionCommandTitle.selectOption }

  /// The option of the scope of the button, when the button runs this
  /// command.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: The option, or `nil`.
  private func option(in context: CommandContext) -> PermissionOptionChoice? {
    context.permissionOption.flatMap { $0.command == id ? $0 : nil }
  }

  /// Available in the scope of its button while the request waits.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: The availability.
  func availability(in context: CommandContext) -> Availability {
    guard option(in: context) != nil else { return .permissionNoOptionButton }
    return MainActor.assumeIsolated { isPending() } ? .available : .permissionNoOptionButton
  }

  /// Selects the option of the scope of the button.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: `true` when the context has the option.
  func run(in context: CommandContext) -> Bool {
    guard let option = option(in: context) else { return false }
    let path = context.path
    MainActor.assumeIsolated { action(path, option.id) }
    return true
  }
}

/// The blocks of the commands that a permission card binds.
struct PermissionCommandBlocks {
  /// The session model that holds the request. The answer commands of the
  /// card act on it.
  var session: SessionModel?

  /// The report that gets the method of each request that an answer command
  /// of the card starts, or `nil`.
  var requestStartReport: ObservationReport<String>?

  /// Whether the menus show the answer commands of the card: `false` while
  /// the host turns off `control`.
  var answersInMenus = true

  /// Tells if the request still waits.
  var isPending: @MainActor () -> Bool = { false }

  /// Cancels the request (outcome `cancelled`).
  var cancel: @MainActor () -> Void = {}

  /// Tells if the request has a `reject_once` option.
  var canRejectWithComment: @MainActor () -> Bool = { false }

  /// Shows the comment row, with the path of the scope of the card.
  var showComment: @MainActor (FocusPath) -> Void = { _ in }

  /// Rejects the request with the comment, with the path of the invocation.
  var sendComment: @MainActor (FocusPath) -> Void = { _ in }

  /// Tells if the card shows a terminal link.
  var hasTerminal: @MainActor () -> Bool = { false }

  /// Tells if the card shows its terminal.
  var showsTerminal: @MainActor () -> Bool = { false }

  /// Shows or hides the terminal.
  var toggleTerminal: @MainActor () -> Void = {}
}

/// One binding of the commands of a permission card at one scope path, for
/// the life of one card: the commands of the card at the scope of the card,
/// or the default action of the comment row at the scope of the row.
///
/// The registered definitions read the blocks when the registry checks or
/// runs them, so new blocks take effect with no new registration. The mount
/// is the holder of its path in `CommandSystem.mount(at:by:register:)`, the
/// one mount of the path. The card mount registers its own Cancel Request
/// (`CommandDefinition.cancelRequest(isAvailable:_:)`), because a second mount at the same
/// path, such as the mount of `.cancelCommand(isActive:_:)`, would stop the
/// registration of the first.
@MainActor
final class PermissionCommandsMount {
  /// The scope that a mount binds at.
  enum Place {
    /// The scope of the card: the answer commands, Select Answer, Cancel
    /// Request, Reject with Comment… and the terminal command. No default
    /// action (D259).
    case card

    /// The scope of the comment row: Reject with Comment, its default action
    /// with `takesReturnInFields`.
    case commentRow
  }

  /// The answer verbs that the card mount registers at the scope of the card.
  static let answerVerbs = AgentCommandVerb.allCases.filter { $0.permissionKind != nil }

  /// The ids that the card mount registers with
  /// `CommandRegistry.register(_:at:)`.
  static let cardCommandIDs: [CommandID] =
    [.cancel, .rejectWithComment, .toggleTerminal, .selectPermissionOption] + answerVerbs.map(\.id)

  /// The target of the answer commands of the card: the session model of the
  /// card, with no other part of a thread.
  private let answers = AgentCommandTarget()

  /// The scope that the mount binds at.
  let place: Place

  /// The blocks that the registered commands read.
  var blocks = PermissionCommandBlocks()

  /// The system and the path of the current registration, or `nil` while
  /// detached.
  private var attachment: (system: CommandSystem, path: FocusPath)?

  /// Makes a detached mount.
  ///
  /// - Parameter place: The scope that the mount binds at.
  init(place: Place) {
    self.place = place
  }

  /// Gives the mount the newest blocks. The registration stays as it is.
  ///
  /// - Parameter blocks: The blocks of the newest update of the card.
  func update(_ blocks: PermissionCommandBlocks) {
    self.blocks = blocks
    answers.session = blocks.session
    answers.requestStartReport = blocks.requestStartReport
  }

  /// Registers the commands at `path` in `system`. A mount that is attached
  /// at another place detaches from it first.
  ///
  /// - Parameters:
  ///   - system: The system to register in.
  ///   - path: The scope path to register at.
  func attach(to system: CommandSystem, at path: FocusPath) {
    if let attachment, attachment.system !== system || attachment.path != path {
      detach()
    }
    attachment = (system, path)
    let place = place
    system.mount(at: path, by: self) { [weak self] registry in
      switch place {
      case .card: self?.registerCardCommands(in: &registry, at: path)
      case .commentRow: self?.bindCommentDefault(in: &registry, at: path)
      }
    }
  }

  /// Registers the commands of the card at its scope: the five answer
  /// verbs, Select Answer, Cancel Request, Reject with Comment… and the
  /// terminal command.
  ///
  /// - Parameters:
  ///   - registry: The registry of the mount.
  ///   - path: The path of the scope of the card.
  private func registerCardCommands(in registry: inout CommandRegistry, at path: FocusPath) {
    let inMenus = blocks.answersInMenus
    for verb in Self.answerVerbs {
      registry.register(AgentCommand.definition(of: verb, for: answers, key: nil, inMenus: inMenus), at: path)
    }
    registry.register(
      .selectPermissionOption(isPending: { [weak self] in self?.blocks.isPending() ?? false }) {
        [weak self] invocation, option in self?.selectOption(option, at: invocation)
      }, at: path)
    registry.register(
      .cancelRequest(isAvailable: { [weak self] in self?.blocks.isPending() ?? false }) { [weak self] in
        self?.blocks.cancel()
      }, at: path)
    registry.register(
      .rejectWithCommentOpener(
        inMenus: inMenus, isAvailable: { [weak self] in self?.blocks.canRejectWithComment() ?? false }
      ) { [weak self] _ in self?.blocks.showComment(path) }, at: path)
    registry.register(
      .toggleTerminal(
        isAvailable: { [weak self] in self?.blocks.hasTerminal() ?? false },
        showsTerminal: { [weak self] in self?.blocks.showsTerminal() ?? false }
      ) { [weak self] in self?.blocks.toggleTerminal() }, at: path)
  }

  /// Select Answer: runs Approve Request at `invocation` with the option of
  /// a kind that the kit does not know. The kit puts such an option on the
  /// allow side of the answer filter; that is a convention of the kit, not a
  /// meaning that the agent gives.
  ///
  /// - Parameters:
  ///   - option: The id of the option.
  ///   - invocation: The path of the invocation.
  private func selectOption(_ option: PermissionOptionId, at invocation: FocusPath) {
    let payload = CommandPayload(values: [AgentCommandPayload.optionKey: option.rawValue])
    _ = attachment?.system.registry.perform(AgentCommandVerb.approvePending.id, at: invocation, payload: payload)
  }

  /// Binds Reject with Comment as the default action of the comment row,
  /// with `takesReturnInFields`.
  ///
  /// - Parameters:
  ///   - registry: The registry of the mount.
  ///   - path: The path of the scope of the comment row.
  private func bindCommentDefault(in registry: inout CommandRegistry, at path: FocusPath) {
    registry.bindDefaultAction(
      .rejectWithComment(
        inMenus: blocks.answersInMenus, isAvailable: { [weak self] in self?.blocks.canRejectWithComment() ?? false }
      ) {
        [weak self] invocation in self?.blocks.sendComment(invocation)
      }, at: path, takesReturnInFields: true)
  }

  /// Removes the registrations of this mount. A detached mount does nothing.
  func detach() {
    guard let attachment else { return }
    self.attachment = nil
    let path = attachment.path
    let place = place
    attachment.system.unmount(at: path, by: self) { registry in
      switch place {
      case .card:
        for id in Self.cardCommandIDs {
          registry.unregister(id, at: path)
        }
      case .commentRow:
        registry.unbindDefaultAction(.rejectWithComment, at: path)
      }
    }
  }
}

extension View {
  /// Binds the commands of a permission card at a scope of the card, while
  /// this view is on screen: the commands of the card, or the default action
  /// of its comment row (``PermissionCommandsMount``).
  ///
  /// The modifier binds the commands only when the nearest enclosing
  /// `.commandScope` ends with `segment`. With another enclosing scope, no
  /// enclosing scope or no command system, it binds nothing. The newest
  /// blocks run.
  ///
  /// - Parameters:
  ///   - segment: The segment of the scope: `agentRequest:<id>` for the card,
  ///     or `agentPermissionComment:<id>` for its comment row.
  ///   - place: The scope that the mount binds at.
  ///   - blocks: The blocks of the commands.
  /// - Returns: A view that binds the commands while it is on screen.
  func permissionCommands(
    at segment: FocusSegment, place: PermissionCommandsMount.Place, _ blocks: PermissionCommandBlocks
  ) -> some View {
    modifier(PermissionCommandsModifier(segment: segment, place: place, blocks: blocks))
  }
}

/// The modifier of `permissionCommands(at:place:_:)`: it keeps one
/// ``PermissionCommandsMount`` for the life of the view, gives it the newest
/// blocks, and attaches it while the view is on screen at its scope.
private struct PermissionCommandsModifier: ViewModifier {
  /// The segment of the scope.
  let segment: FocusSegment

  /// The blocks of the newest update.
  let blocks: PermissionCommandBlocks

  /// The system the mount registers in, or `nil` with no system installed.
  @Environment(\.commandSystem) private var system

  /// The path of the nearest enclosing scope, or `nil` above each scope.
  @Environment(\.commandScopePath) private var path

  /// The mount of this view. It is no observed state, so a write to it
  /// redraws nothing.
  @State private var mount: PermissionCommandsMount

  /// Makes the modifier.
  ///
  /// - Parameters:
  ///   - segment: The segment of the scope.
  ///   - place: The scope that the mount binds at.
  ///   - blocks: The blocks of the commands.
  init(segment: FocusSegment, place: PermissionCommandsMount.Place, blocks: PermissionCommandBlocks) {
    self.segment = segment
    self.blocks = blocks
    _mount = State(initialValue: PermissionCommandsMount(place: place))
  }

  func body(content: Self.Content) -> some View {
    let _ = mount.update(blocks)
    content
      .onAppear { attach() }
      .onChange(of: path) { attach() }
      // A new availability or a new title of a command mounts the commands
      // again: the refresh redraws the buttons of the commands, as the mount
      // of an elicitation card does (`ElicitationCommandsModifier`).
      .onChange(of: blocks.canRejectWithComment()) { attach() }
      .onChange(of: blocks.showsTerminal()) { attach() }
      .onChange(of: blocks.answersInMenus) { attach() }
      .onDisappear { mount.detach() }
  }

  /// Attaches the mount at the current path when it ends with the segment.
  /// Otherwise, or with no system, detaches it.
  private func attach() {
    guard let system, let path, RequestCardScope.isOwn(path, card: segment) else {
      mount.detach()
      return
    }
    mount.attach(to: system, at: path)
  }
}
