import EditorCommands
import EditorCommandsUI
import SwiftUI

// The keymap commands of a request card (user rule of EditorKit ^d6xz3gm:
// each key that is not a typed character goes key → keymap → command).
//
// An elicitation card (a form card or a URL card) binds these commands at the
// scope of its card:
//
// - Cancel (`edit.cancel`, Esc), the one standard Cancel command of
//   EditorKit. It cancels the elicitation, or stops the wait of a URL card.
// - Submit Answer (`agent.submitElicitation`), on a form card only. It is
//   the default action of the card (`StandardRole.defaultAction`, Return):
//   the mount binds it with `CommandRegistry.bindDefaultAction(_:at:)`, which
//   offers the role and binds Return to the role at the scope of the card.
//   The kit binds no Return of its own. Submit Answer sends the answers. It
//   is available only while each field passes validation. While it is not
//   available, the role does not take Return: Return goes on to the default
//   action of an enclosing scope, and with none to the next binding, such as
//   `nav.drillIn`.
// - Decline Request (`agent.declineElicitation`), with no key. It declines
//   the elicitation, as the Decline button does.
//
// Submit Answer and Decline Request are rows of the Session menu and of the
// context menu of the card. Cancel is a row of the Edit menu.
//
// One mount registers the commands. EditorKit keeps one current mount for
// each scope path (`CommandSystem.mount(at:by:register:)`), so a second
// mount at the same path, such as the mount of `.cancelCommand(isActive:_:)`,
// would stop the registration of the first. The mount thus registers
// `CommandDefinition.cancel(isActive:_:)`, the definition that
// `.cancelCommand(isActive:_:)` registers, next to the other commands.
//
// A card binds its commands only at the scope of its own card: the nearest
// enclosing scope must end with the segment of the card (`agentRequest:<id>`
// or `agentElicitation:<id>`). In a host scope that is not the scope of the
// card, the card binds nothing. Thus two cards in one host scope do not bind
// at the same path, where the last card would take the keys of the other
// card, and a card does not take the place of the Cancel of the host.
//
// A text input in the card keeps the text meaning of its keys: its scope is
// nearer than the scope of the card. Return in a one-line input is Commit
// Edit of the input. The commit action of the input presses Submit only
// while the form is complete (`ElicitationView.submitOnReturn()`), and does
// nothing while the form is not complete. Return in a multi-line input is
// Insert New Line. Esc in an input with an open in-place edit is Cancel Edit
// of the input.

extension CommandID {
  /// `agent.submitElicitation`: Submit Answer. Sends the answers of the
  /// elicitation form that has the focus. It is the default action of the
  /// card (`StandardRole.defaultAction`, Return).
  static let submitElicitation = CommandID(AgentCommandVerb.idPrefix + "submitElicitation")

  /// `agent.declineElicitation`: Decline Request. Declines the elicitation
  /// that has the focus. No key.
  static let declineElicitation = CommandID(AgentCommandVerb.idPrefix + "declineElicitation")
}

/// The places of the elicitation commands in the menus.
private enum ElicitationCommandPlacement {
  /// The menu group of the request verbs in the Session menu.
  static let menuGroup = "agentRequest"

  /// The context menu group of the actions on the item.
  static let contextMenuGroup = 0

  /// Submit Answer in the Session menu: after Approve Request and Reject
  /// Request.
  static let submitMenu = MenuPlacement(path: .session, group: menuGroup, order: 2)

  /// Decline Request in the Session menu: after Submit Answer.
  static let declineMenu = MenuPlacement(path: .session, group: menuGroup, order: 3)

  /// Submit Answer in the context menu of the card: the first row.
  static let submitContextMenu = ContextMenuPlacement(group: contextMenuGroup, order: 0)

  /// Decline Request in the context menu of the card: after Submit Answer.
  static let declineContextMenu = ContextMenuPlacement(group: contextMenuGroup, order: 1)
}

extension CommandDefinition {
  /// The definition of Submit Answer (`agent.submitElicitation`) that runs
  /// `action`.
  ///
  /// - Parameters:
  ///   - isAvailable: Tells if each field of the form passes validation. The
  ///     registry reads it each time it checks the command, on the main
  ///     actor.
  ///   - action: Sends the answers. It runs on the main actor.
  /// - Returns: The definition, with no key of its own, and a row in the
  ///   Session menu and in the context menu of the card. Return comes from
  ///   `CommandRegistry.bindDefaultAction(_:at:)`, which binds the
  ///   definition to `StandardRole.defaultAction`.
  static func submitElicitation(
    isAvailable: @escaping @MainActor () -> Bool,
    _ action: @escaping @MainActor () -> Void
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
  /// - Returns: The definition, with no key, and a row in the Session menu
  ///   and in the context menu of the card.
  static func declineElicitation(
    isAvailable: @escaping @MainActor () -> Bool,
    _ action: @escaping @MainActor () -> Void
  ) -> CommandDefinition {
    CommandDefinition(
      id: .declineElicitation,
      title: .static(ElicitationCardCommand.declineTitle),
      icon: ElicitationView.declineSymbol,
      menu: ElicitationCommandPlacement.declineMenu,
      contextMenu: ElicitationCommandPlacement.declineContextMenu,
      make: { _ in
        ElicitationCardCommand(
          id: .declineElicitation, title: ElicitationCardCommand.declineTitle, isAvailable: isAvailable,
          unavailable: .elicitationCannotDecline, action: action)
      }
    )
  }
}

/// The command value of Submit Answer and of Decline Request: it runs the
/// action of the card that bound it.
///
/// `Command.run(in:)` is a `nonisolated` requirement, so the run goes to the
/// main actor through `MainActor.assumeIsolated`, as the Cancel command of
/// EditorKit does.
nonisolated private struct ElicitationCardCommand: EditorCommands.Command {
  /// The title of Submit Answer.
  static var submitTitle: String { String(localized: "Submit Answer", bundle: .module) }

  /// The title of Decline Request.
  static var declineTitle: String { String(localized: "Decline Request", bundle: .module) }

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

  /// Available while ``isAvailable`` is `true`. Otherwise unavailable, so the
  /// offer of the default action does not take Return, and Return goes on to
  /// the default action of an enclosing scope, or to the next binding.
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

nonisolated extension Availability {
  /// The availability of Submit Answer while a field of the form does not
  /// pass validation.
  static var elicitationNotComplete: Availability {
    .unavailable(reason: String(localized: "The answer is not complete.", bundle: .module))
  }

  /// The availability of Decline Request while the card cannot decline, such
  /// as a URL card that waits for the browser.
  static var elicitationCannotDecline: Availability {
    .unavailable(reason: String(localized: "The request cannot be declined now.", bundle: .module))
  }
}

/// The blocks of the commands of an elicitation card.
struct ElicitationCommandBlocks {
  /// Cancels the elicitation, or stops the wait of a URL card.
  var cancel: @MainActor () -> Void = {}

  /// Tells if the card can decline now.
  var canDecline: @MainActor () -> Bool = { false }

  /// Declines the elicitation.
  var decline: @MainActor () -> Void = {}

  /// Tells if each field of the form passes validation.
  var canSubmit: @MainActor () -> Bool = { false }

  /// Sends the answers, or `nil` for a card with no Submit, such as a URL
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
  /// while this view is on screen: Cancel (`edit.cancel`, Esc), Decline
  /// Request (`agent.declineElicitation`), and, when `blocks` has a submit
  /// block, Submit Answer (`agent.submitElicitation`), the default action of
  /// the card (`StandardRole.defaultAction`, Return).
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
/// one mount of the path. The mount binds Submit Answer as the default action
/// of the card (`CommandRegistry.bindDefaultAction(_:at:)`), and removes it
/// with `CommandRegistry.unbindDefaultAction(_:at:)`.
@MainActor
final class ElicitationCommandsMount {
  /// The ids that the mount registers with `CommandRegistry.register(_:at:)`.
  /// Submit Answer is not one of them: the mount binds it with
  /// `CommandRegistry.bindDefaultAction(_:at:)`.
  static let commandIDs: [CommandID] = [.cancel, .declineElicitation]

  /// The blocks that the registered commands read.
  var blocks = ElicitationCommandBlocks()

  /// The system and the path of the current registration, and whether it
  /// binds Submit Answer as the default action, or `nil` while detached.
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
    system.mount(at: path, by: self) { [weak self] registry in
      registry.register(.cancel { self?.blocks.cancel() }, at: path)
      if submits {
        registry.bindDefaultAction(
          .submitElicitation(isAvailable: { self?.blocks.canSubmit() ?? false }) { self?.blocks.submit?() },
          at: path)
      }
      registry.register(
        .declineElicitation(isAvailable: { self?.blocks.canDecline() ?? false }) { self?.blocks.decline() },
        at: path)
    }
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
