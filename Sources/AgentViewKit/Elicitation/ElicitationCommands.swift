import EditorCommands
import EditorCommandsUI
import EditorSwiftUI
import SwiftUI

// The commands of a request card, and then the keys that the keymap binds to
// them (user rule of EditorKit ^d6xz3gm: each key that is not a typed
// character goes key → keymap → command; TestudoApp decisions D137 (d) and
// D255 (c); card ^jsjt7y8).
//
// The commands of the card. An elicitation card (a form card or a URL card)
// binds them at the scope of its card:
//
// - Send Answer (`agent.submitElicitation`), on a form card only. It is
//   available while each field of the form passes validation. It first
//   commits the in-place edit of the field that has the focus (`edit.commit`
//   at the path of the invocation), and then sends the answers.
// - Cancel Request (`edit.cancel`, the one standard Cancel command of
//   EditorKit). It is available while the card can cancel its request: on
//   each card that shows a request. It dismisses the request (action
//   `cancel`), or stops the wait of a URL card.
// - Decline Request (`agent.declineElicitation`). It says no to the request
//   (action `decline`).
//
// The buttons of the card run the same commands (EditorKit
// `EditorButton(command:)`), so each button shows the key of its command in
// its tooltip.
//
// The commands of a field of the form are the EditorKit edit rows:
//
// - Commit Edit (`edit.commit`) keeps the edit. It sends nothing.
// - Insert New Line (`edit.insertNewline`), in a multi-line field only.
// - Cancel Edit (`edit.cancel` of the field), available only while an edit
//   is in progress. It puts the text back and leaves the field
//   (`nav.drillOut`).
//
// The keymap:
//
// - Return is Send Answer: the mount binds it as the default action of the
//   card (`StandardRole.defaultAction`) with
//   `CommandRegistry.bindDefaultAction(_:at:takesReturnInFields:)`, so Return
//   also runs it in a one-line or a multi-line field of the card. While
//   Send Answer is not available, the role does not take Return: Return
//   goes on to the default action of an enclosing scope, and with none to the
//   next binding, such as `nav.drillIn`.
// - Command-Return is a second key of Send Answer.
// - Shift-Return is Insert New Line in a multi-line field.
// - Esc is Cancel Edit while an edit is in progress. With no edit in
//   progress, Esc goes on to Cancel Request.
// - Decline Request has no key.
//
// Send Answer, Decline Request and Cancel Request are rows of the Session
// menu and of the context menu of the card, in that order. In the context
// menu, Copy Request comes after them.
//
// One mount registers the commands. EditorKit keeps one current mount for
// each scope path (`CommandSystem.mount(at:by:register:)`), so a second
// mount at the same path, such as the mount of `.cancelCommand(isActive:_:)`,
// would stop the registration of the first. The mount thus registers its own
// definition of `edit.cancel` (Cancel Request), next to the other commands.
//
// A card binds its commands only at the scope of its own card: the nearest
// enclosing scope must end with the segment of the card (`agentRequest:<id>`
// or `agentElicitation:<id>`). In a host scope that is not the scope of the
// card, the card binds nothing. Thus two cards in one host scope do not bind
// at the same path, where the last card would take the keys of the other
// card, and a card does not take the place of the Cancel of the host.

extension CommandID {
  /// `agent.submitElicitation`: Send Answer. Commits the in-place edit of
  /// the field that has the focus, and then sends the answers of the
  /// elicitation form. It is the default action of the card
  /// (`StandardRole.defaultAction`, Return and Command-Return).
  static let submitElicitation = CommandID(AgentCommandVerb.idPrefix + "submitElicitation")

  /// `agent.declineElicitation`: Decline Request. Says no to the elicitation
  /// that has the focus (action `decline`). No key.
  static let declineElicitation = CommandID(AgentCommandVerb.idPrefix + "declineElicitation")
}

/// The places of the elicitation commands in the menus. A lower order comes
/// first.
private enum ElicitationCommandPlacement {
  /// The menu group of the request verbs in the Session menu: the group of
  /// the commands of a permission card (``PermissionSlot/menuGroup``), so the
  /// commands of each request card stay together.
  static let menuGroup = PermissionSlot.menuGroup

  /// The context menu group of the actions on the item: the group of the
  /// commands of a permission card (``PermissionSlot/contextMenuGroup``) and
  /// of Copy Request.
  static let contextMenuGroup = PermissionSlot.contextMenuGroup

  /// The order of Send Answer in the Session menu: 2. Each command of a
  /// permission card (``PermissionSlot``) has an order below 2, so Send
  /// Answer comes after them.
  static let submitMenuOrder: Double = 2

  /// The order of Decline Request in the Session menu: 3, after Send Answer
  /// (2) and before Cancel Request (4).
  static let declineMenuOrder: Double = 3

  /// The order of Cancel Request in the Session menu: 4, after Decline
  /// Request (3). It is the last row of the group.
  static let cancelMenuOrder: Double = 4

  /// The order of Send Answer in the context menu of the card: 0, the first
  /// row of the group.
  static let submitContextMenuOrder: Double = 0

  /// The order of Decline Request in the context menu of the card: 1, after
  /// Send Answer (0) and before Cancel Request (1.5).
  static let declineContextMenuOrder: Double = 1

  /// The order of Cancel Request in the context menu of the card: 1.5, after
  /// Decline Request (1) and before Copy Request (2 in the same group). Thus
  /// the three answers of the card stay together, as the answers of a
  /// permission card do.
  static let cancelContextMenuOrder: Double = 1.5

  /// Send Answer in the Session menu: after the commands of a permission
  /// card.
  static let submitMenu = MenuPlacement(path: .session, group: menuGroup, order: submitMenuOrder)

  /// Decline Request in the Session menu: after Send Answer.
  static let declineMenu = MenuPlacement(path: .session, group: menuGroup, order: declineMenuOrder)

  /// Cancel Request in the Session menu: after Decline Request.
  static let cancelMenu = MenuPlacement(path: .session, group: menuGroup, order: cancelMenuOrder)

  /// Send Answer in the context menu of the card: the first row.
  static let submitContextMenu = ContextMenuPlacement(group: contextMenuGroup, order: submitContextMenuOrder)

  /// Decline Request in the context menu of the card: after Send Answer.
  static let declineContextMenu = ContextMenuPlacement(group: contextMenuGroup, order: declineContextMenuOrder)

  /// Cancel Request in the context menu of the card: after Decline Request
  /// and before Copy Request.
  static let cancelContextMenu = ContextMenuPlacement(group: contextMenuGroup, order: cancelContextMenuOrder)
}

extension CommandDefinition {
  /// The definition of Send Answer (`agent.submitElicitation`) that runs
  /// `action`.
  ///
  /// - Parameters:
  ///   - isAvailable: Tells if each field of the form passes validation. The
  ///     registry reads it each time it checks the command, on the main
  ///     actor.
  ///   - action: Commits the in-place edit at the path of the invocation and
  ///     sends the answers. It runs on the main actor.
  /// - Returns: The definition, with no key of its own, the title Send
  ///   Answer for the button and the menus, and a row in the Session menu
  ///   and in the context menu of the card. Return comes from
  ///   `CommandRegistry.bindDefaultAction(_:at:takesReturnInFields:)`, which
  ///   binds the definition to `StandardRole.defaultAction`.
  static func submitElicitation(
    isAvailable: @escaping @MainActor () -> Bool,
    _ action: @escaping @MainActor (FocusPath) -> Void
  ) -> CommandDefinition {
    CommandDefinition(
      id: .submitElicitation,
      title: .static(ElicitationCardCommand.submitTitle),
      icon: ElicitationView.submitSymbol,
      menu: ElicitationCommandPlacement.submitMenu,
      contextMenu: ElicitationCommandPlacement.submitContextMenu,
      make: { _ in
        ElicitationCardCommand(
          id: .submitElicitation, title: ElicitationCardCommand.submitTitle, isAvailable: isAvailable,
          unavailable: .elicitationNotComplete, action: action)
      }
    )
  }

  /// The definition of Decline Request (`agent.declineElicitation`) that
  /// runs `action`.
  ///
  /// - Parameters:
  ///   - isAvailable: Tells if the card can decline now. The registry reads
  ///     it each time it checks the command, on the main actor.
  ///   - action: Declines the elicitation. It runs on the main actor.
  /// - Returns: The definition, with no key, the button title Decline, and a
  ///   row in the Session menu and in the context menu of the card.
  static func declineElicitation(
    isAvailable: @escaping @MainActor () -> Bool,
    _ action: @escaping @MainActor () -> Void
  ) -> CommandDefinition {
    CommandDefinition(
      id: .declineElicitation,
      title: .static(ElicitationCardCommand.declineTitle),
      buttonTitle: .static(ElicitationCardCommand.declineButtonTitle),
      icon: ElicitationView.declineSymbol,
      menu: ElicitationCommandPlacement.declineMenu,
      contextMenu: ElicitationCommandPlacement.declineContextMenu,
      make: { _ in
        ElicitationCardCommand(
          id: .declineElicitation, title: ElicitationCardCommand.declineTitle, isAvailable: isAvailable,
          unavailable: .elicitationCannotDecline, action: { _ in action() })
      }
    )
  }

  /// The definition of Cancel Request: the standard Cancel command of
  /// EditorKit (`edit.cancel`) at the scope of a request card, which runs
  /// `action`.
  ///
  /// The command is available while the card can cancel its request, so Esc
  /// with no edit in progress in a field goes on to it. While the card cannot
  /// cancel, the command is unavailable with the reason
  /// `Availability.elicitationCannotCancel`, and Esc goes on to the next
  /// binding.
  ///
  /// - Parameters:
  ///   - isAvailable: Tells if the card can cancel its request now. The
  ///     registry reads it each time it checks the command, on the main
  ///     actor.
  ///   - action: Dismisses the request (action `cancel`), or stops the wait
  ///     of a URL card. It runs on the main actor.
  /// - Returns: The definition, with Esc in the CUA layer, the button title
  ///   Cancel, and a row in the Session menu and in the context menu of the
  ///   card.
  static func cancelRequest(
    isAvailable: @escaping @MainActor () -> Bool,
    _ action: @escaping @MainActor () -> Void
  ) -> CommandDefinition {
    CommandDefinition(
      id: .cancel,
      title: .static(ElicitationCardCommand.cancelTitle),
      buttonTitle: .static(ElicitationCardCommand.cancelButtonTitle),
      icon: ElicitationView.cancelSymbol,
      menu: ElicitationCommandPlacement.cancelMenu,
      contextMenu: ElicitationCommandPlacement.cancelContextMenu,
      keys: [.cua: StandardChords.leave],
      make: { _ in
        ElicitationCardCommand(
          id: .cancel, title: ElicitationCardCommand.cancelTitle, isAvailable: isAvailable,
          unavailable: .elicitationCannotCancel, action: { _ in action() })
      }
    )
  }
}

/// The command value of Send Answer, Decline Request and Cancel Request:
/// it runs the action of the card that bound it, with the path of the
/// invocation.
///
/// `Command.run(in:)` is a `nonisolated` requirement, so the run goes to the
/// main actor through `MainActor.assumeIsolated`, as the Cancel command of
/// EditorKit does.
nonisolated struct ElicitationCardCommand: EditorCommands.Command {
  /// The title of Send Answer, which is also the title of its button: it
  /// says the result, the answers go to the agent (HIG Alerts: "Aim for a
  /// one- or two-word title that describes the result of selecting the
  /// button.").
  static var submitTitle: String { String(localized: "Send Answer", bundle: .module) }

  /// The title of Decline Request.
  static var declineTitle: String { String(localized: "Decline Request", bundle: .module) }

  /// The title of the button of Decline Request.
  static var declineButtonTitle: String { String(localized: "Decline", bundle: .module) }

  /// The title of Cancel Request.
  static var cancelTitle: String { String(localized: "Cancel Request", bundle: .module) }

  /// The title of the button of Cancel Request.
  static var cancelButtonTitle: String { String(localized: "Cancel", bundle: .module) }

  /// The command id.
  let id: CommandID

  /// The title of the command.
  let title: String

  /// Tells if the command can run now.
  let isAvailable: @MainActor () -> Bool

  /// The availability while the command cannot run.
  let unavailable: Availability

  /// Runs the command with the path of the invocation.
  let action: @MainActor (FocusPath) -> Void

  /// Available while ``isAvailable`` is `true`. Otherwise unavailable, so the
  /// offer of the default action does not take Return, and Return goes on to
  /// the default action of an enclosing scope, or to the next binding.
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

nonisolated extension Availability {
  /// The availability of Send Answer while a field of the form does not
  /// pass validation.
  static var elicitationNotComplete: Availability {
    .unavailable(reason: String(localized: "The answer is not complete.", bundle: .module))
  }

  /// The availability of Decline Request while the card cannot decline, such
  /// as a URL card that waits for the browser.
  static var elicitationCannotDecline: Availability {
    .unavailable(reason: String(localized: "The request cannot be declined now.", bundle: .module))
  }

  /// The availability of Cancel Request while the card cannot cancel its
  /// request.
  static var elicitationCannotCancel: Availability {
    .unavailable(reason: String(localized: "The request can’t be canceled now.", bundle: .module))
  }
}

/// The blocks of the commands of an elicitation card.
struct ElicitationCommandBlocks {
  /// Tells if the card can cancel its request now.
  var canCancel: @MainActor () -> Bool = { false }

  /// Dismisses the elicitation (action `cancel`), or stops the wait of a URL
  /// card.
  var cancel: @MainActor () -> Void = {}

  /// Tells if the card can decline now.
  var canDecline: @MainActor () -> Bool = { false }

  /// Declines the elicitation.
  var decline: @MainActor () -> Void = {}

  /// Tells if each field of the form passes validation.
  var canSubmit: @MainActor () -> Bool = { false }

  /// Sends the answers, or `nil` for a card with no Send Answer, such as a URL
  /// card.
  var submit: (@MainActor () -> Void)?
}

/// Tells if a scope path is the scope of one request card.
enum RequestCardScope {
  /// Tells if the nearest enclosing scope at `path` is the scope of the card
  /// of `card`.
  ///
  /// - Parameters:
  ///   - path: The path of the nearest enclosing scope, or `nil`.
  ///   - card: The segment of the scope of the card, such as
  ///     `agentElicitation:<id>`.
  /// - Returns: `true` when the last segment of `path` is `card`.
  static func isOwn(_ path: FocusPath?, card: FocusSegment) -> Bool {
    path?.segments.last == card
  }
}

extension View {
  /// Binds the commands of an elicitation card at the scope of the card,
  /// while this view is on screen: Cancel Request (`edit.cancel`, Esc),
  /// Decline Request (`agent.declineElicitation`), and, when `blocks` has a
  /// submit block, Send Answer (`agent.submitElicitation`), the default
  /// action of the card (`StandardRole.defaultAction`, Return and
  /// Command-Return, also in a field of the card).
  ///
  /// The modifier binds the commands only when the nearest enclosing
  /// `.commandScope` is the scope of the card: its path ends with `card`.
  /// With another enclosing scope, no enclosing scope or no command system,
  /// the modifier binds nothing. The newest blocks run.
  ///
  /// - Parameters:
  ///   - card: The segment of the scope of the card,
  ///     `agentElicitation:<id>`.
  ///   - blocks: The blocks of the commands.
  /// - Returns: A view that binds the commands while it is on screen.
  func elicitationCommands(card: FocusSegment, _ blocks: ElicitationCommandBlocks) -> some View {
    modifier(ElicitationCommandsModifier(card: card, blocks: blocks))
  }

  /// Binds Cancel (`edit.cancel`, Esc) with `.cancelCommand(isActive:_:)` at
  /// the scope of a request card, while this view is on screen.
  ///
  /// The binding is a view in the background of the card, so the card keeps
  /// its identity and its state. It binds Cancel only when the nearest
  /// enclosing `.commandScope` is the scope of the card: its path ends with
  /// `card`. Otherwise it binds nothing.
  ///
  /// - Parameters:
  ///   - card: The segment of the scope of the card, such as
  ///     `agentRequest:<id>`.
  ///   - action: Cancels the request.
  /// - Returns: The card, with the binding in its background.
  func requestCardCancelCommand(card: FocusSegment, _ action: @escaping @MainActor () -> Void) -> some View {
    background { RequestCardCancelBinding(card: card, action: action) }
  }
}

/// The view of `requestCardCancelCommand(card:_:)`: a view with no size that
/// binds Cancel with `.cancelCommand(isActive:_:)` when the nearest enclosing
/// scope is the scope of the card.
private struct RequestCardCancelBinding: View {
  /// The segment of the scope of the card.
  let card: FocusSegment

  /// Cancels the request.
  let action: @MainActor () -> Void

  /// The path of the nearest enclosing scope, or `nil` above each scope.
  @Environment(\.commandScopePath) private var path

  var body: some View {
    if RequestCardScope.isOwn(path, card: card) {
      Color.clear
        .frame(width: 0, height: 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .cancelCommand(action)
    }
  }
}

/// The modifier of `elicitationCommands(card:_:)`: it keeps one
/// ``ElicitationCommandsMount`` for the life of the view, gives it the
/// newest blocks, and attaches it while the view is on screen at the scope of
/// its card.
private struct ElicitationCommandsModifier: ViewModifier {
  /// The segment of the scope of the card.
  let card: FocusSegment

  /// The blocks of the newest update.
  let blocks: ElicitationCommandBlocks

  /// The system the mount registers in, or `nil` with no system installed.
  @Environment(\.commandSystem) private var system

  /// The path of the nearest enclosing scope, or `nil` above each scope.
  @Environment(\.commandScopePath) private var path

  /// The mount of this view. It is no observed state, so a write to it
  /// redraws nothing.
  @State private var mount = ElicitationCommandsMount()

  func body(content: Content) -> some View {
    let _ = mount.update(blocks)
    content
      .onAppear { attach() }
      .onChange(of: path) { attach() }
      // A new availability of a command mounts the commands again: the
      // refresh redraws the buttons of the commands, such as the enabled
      // state of Send Answer when the form becomes complete. EditorKit command
      // buttons do not follow a change of availability by themselves; this
      // re-mount stays until EditorKit gives command buttons that follow it
      // (the ask of ^jsjt7y8).
      .onChange(of: blocks.canSubmit()) { attach() }
      .onChange(of: blocks.canDecline()) { attach() }
      .onChange(of: blocks.canCancel()) { attach() }
      .onDisappear { mount.detach() }
  }

  /// Attaches the mount at the current path when it is the scope of the
  /// card. Otherwise, or with no system, detaches it.
  private func attach() {
    guard let system, let path, RequestCardScope.isOwn(path, card: card) else {
      mount.detach()
      return
    }
    mount.attach(to: system, at: path)
  }
}

/// One binding of the commands of an elicitation card at the scope path of
/// the card, for the life of one card.
///
/// The registered definitions read the blocks when the registry checks or
/// runs them, so new blocks take effect with no new registration. The mount
/// is the holder of its path in `CommandSystem.mount(at:by:register:)`, the
/// one mount of the path. The mount binds Send Answer as the default action
/// of the card, for Return and Command-Return on the card and in a field of
/// the card (`CommandRegistry.bindDefaultAction(_:at:takesReturnInFields:)`),
/// and removes it with `CommandRegistry.unbindDefaultAction(_:at:)`.
@MainActor
final class ElicitationCommandsMount {
  /// The ids that the mount registers with `CommandRegistry.register(_:at:)`.
  /// Send Answer is not one of them: the mount binds it with
  /// `CommandRegistry.bindDefaultAction(_:at:takesReturnInFields:)`.
  static let commandIDs: [CommandID] = [.cancel, .declineElicitation]

  /// The blocks that the registered commands read.
  var blocks = ElicitationCommandBlocks()

  /// The system and the path of the current registration, and whether it
  /// binds Send Answer as the default action, or `nil` while detached.
  private var attachment: (system: CommandSystem, path: FocusPath, submits: Bool)?

  /// Makes a detached mount.
  init() {}

  /// Gives the mount the newest blocks. The registration stays as it is. A
  /// card has a submit block for each of its updates, or for none of them.
  ///
  /// - Parameter blocks: The blocks of the newest update of the card.
  func update(_ blocks: ElicitationCommandBlocks) {
    self.blocks = blocks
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
    let submits = blocks.submit != nil
    attachment = (system, path, submits)
    system.mount(at: path, by: self) { [weak self, weak system] registry in
      registry.register(
        .cancelRequest(isAvailable: { self?.blocks.canCancel() ?? false }) { self?.blocks.cancel() }, at: path)
      if submits {
        registry.bindDefaultAction(
          .submitElicitation(isAvailable: { self?.blocks.canSubmit() ?? false }) { invocation in
            self?.submitAnswer(committingAt: invocation, in: system)
          },
          at: path, takesReturnInFields: true)
      }
      registry.register(
        .declineElicitation(isAvailable: { self?.blocks.canDecline() ?? false }) { self?.blocks.decline() },
        at: path)
    }
  }

  /// Send Answer: commits the in-place edit at `invocation` (`edit.commit`,
  /// when a field there has an edit in progress), and then sends the answers
  /// with the submit block.
  ///
  /// - Parameters:
  ///   - invocation: The path where the command runs, such as the path of a
  ///     field of the card, or the path of the card.
  ///   - system: The system of the mount, or `nil` when it has gone.
  private func submitAnswer(committingAt invocation: FocusPath, in system: CommandSystem?) {
    _ = system?.registry.perform(.commitEdit, at: invocation)
    blocks.submit?()
  }

  /// Removes the registrations of this mount and its default action. A
  /// detached mount does nothing.
  func detach() {
    guard let attachment else { return }
    self.attachment = nil
    let path = attachment.path
    let submits = attachment.submits
    attachment.system.unmount(at: path, by: self) { registry in
      for id in Self.commandIDs {
        registry.unregister(id, at: path)
      }
      if submits {
        registry.unbindDefaultAction(.submitElicitation, at: path)
      }
    }
  }
}
