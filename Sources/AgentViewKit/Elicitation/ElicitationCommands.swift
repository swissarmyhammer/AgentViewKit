import EditorCommands
import EditorCommandsUI
import SwiftUI

// The keymap commands of an elicitation form (user rule of EditorKit
// ^d6xz3gm: each key that is not a typed character goes key → keymap →
// command).
//
// The form binds two commands at the scope of its card:
//
// - Cancel (`edit.cancel`, Esc), the one standard Cancel command of
//   EditorKit. It cancels the elicitation.
// - Submit Answer (`agent.submitElicitation`, Return). It sends the answers.
//   It is available only while each field passes validation. While it is
//   not available, it does not take Return, and Return goes on to the next
//   binding.
//
// One mount registers both commands. EditorKit keeps one current mount for
// each scope path (`CommandSystem.mount(at:by:register:)`), so a second
// mount at the same path, such as the mount of `.cancelCommand(isActive:_:)`,
// would stop the registration of the first. The mount thus registers
// `CommandDefinition.cancel(isActive:_:)`, the definition that
// `.cancelCommand(isActive:_:)` registers, next to Submit Answer.
//
// A text input in the form keeps the text meaning of its keys: its scope is
// nearer than the scope of the card. Return in a one-line input is Commit
// Edit of the input, which presses Submit through the commit action of the
// input. Return in a multi-line input is Insert New Line. Esc in an input
// with an open in-place edit is Cancel Edit of the input.

extension CommandID {
  /// `agent.submitElicitation`: Submit Answer. Sends the answers of the
  /// elicitation form that has the focus. Return.
  static let submitElicitation = CommandID(AgentCommandVerb.idPrefix + "submitElicitation")
}

extension CommandDefinition {
  /// The place of Submit Answer in the menu bar: the Session menu, in the
  /// group of the request verbs, after Approve Request and Reject Request.
  private static let submitElicitationMenuPlacement = MenuPlacement(
    path: .session, group: "agentRequest", order: 2)

  /// The definition of Submit Answer (`agent.submitElicitation`) that runs
  /// `action`.
  ///
  /// - Parameters:
  ///   - isAvailable: Tells if each field of the form passes validation. The
  ///     registry reads it each time it checks the command, on the main
  ///     actor.
  ///   - action: Sends the answers. It runs on the main actor.
  /// - Returns: The definition, with Return in the CUA layer, which each
  ///   keymap stack also reads, and a row in the Session menu.
  static func submitElicitation(
    isAvailable: @escaping @MainActor () -> Bool,
    _ action: @escaping @MainActor () -> Void
  ) -> CommandDefinition {
    CommandDefinition(
      id: .submitElicitation,
      title: .static(String(localized: "Submit Answer", bundle: .module)),
      icon: ElicitationView.submitSymbol,
      menu: submitElicitationMenuPlacement,
      keys: [.cua: StandardChords.submit],
      make: { _ in ElicitationSubmitCommand(isAvailable: isAvailable, action: action) }
    )
  }
}

/// The command value of Submit Answer (`agent.submitElicitation`): it runs
/// the action of the form that bound it.
///
/// `Command.run(in:)` is a `nonisolated` requirement, so the run goes to the
/// main actor through `MainActor.assumeIsolated`, as the Cancel command of
/// EditorKit does.
nonisolated private struct ElicitationSubmitCommand: EditorCommands.Command {
  /// Tells if each field of the form passes validation.
  let isAvailable: @MainActor () -> Bool

  /// Sends the answers.
  let action: @MainActor () -> Void

  var id: CommandID { .submitElicitation }

  var title: String { String(localized: "Submit Answer", bundle: .module) }

  /// Available while each field passes validation. Otherwise unavailable,
  /// so the keymap resolver skips the binding and Return goes on to the next
  /// binding.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: The availability.
  func availability(in context: CommandContext) -> Availability {
    MainActor.assumeIsolated { isAvailable() } ? .available : .elicitationNotComplete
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
}

extension View {
  /// Binds Cancel (`edit.cancel`, Esc) and Submit Answer
  /// (`agent.submitElicitation`, Return) of an elicitation form at the
  /// nearest enclosing `.commandScope`, while this view is on screen.
  ///
  /// With no enclosing scope or no command system, the modifier binds
  /// nothing. The newest blocks run.
  ///
  /// - Parameters:
  ///   - canSubmit: Tells if each field of the form passes validation.
  ///   - submit: Sends the answers.
  ///   - cancel: Cancels the elicitation.
  /// - Returns: A view that binds the two commands while it is on screen.
  func elicitationCommands(
    canSubmit: @escaping @MainActor () -> Bool,
    submit: @escaping @MainActor () -> Void,
    cancel: @escaping @MainActor () -> Void
  ) -> some View {
    modifier(ElicitationCommandsModifier(blocks: ElicitationCommandBlocks(
      canSubmit: canSubmit, submit: submit, cancel: cancel)))
  }
}

/// The blocks of the commands of an elicitation form.
struct ElicitationCommandBlocks {
  /// Tells if each field of the form passes validation.
  var canSubmit: @MainActor () -> Bool = { false }

  /// Sends the answers.
  var submit: @MainActor () -> Void = {}

  /// Cancels the elicitation.
  var cancel: @MainActor () -> Void = {}
}

/// The modifier of `elicitationCommands(canSubmit:submit:cancel:)`: it keeps
/// one ``ElicitationCommandsMount`` for the life of the view, gives it the
/// newest blocks, and attaches it while the view is on screen.
private struct ElicitationCommandsModifier: ViewModifier {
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

  /// Attaches the mount at the current path, or detaches it when the view
  /// has no scope or no system.
  private func attach() {
    guard let system, let path else {
      mount.detach()
      return
    }
    mount.attach(to: system, at: path)
  }
}

/// One binding of Cancel and Submit Answer at one scope path, for the life
/// of one form.
///
/// The registered definitions read the blocks when the registry checks or
/// runs them, so new blocks take effect with no new registration. The mount
/// is the holder of its path in `CommandSystem.mount(at:by:register:)`.
@MainActor
final class ElicitationCommandsMount {
  /// The ids that the mount registers.
  static let commandIDs: [CommandID] = [.cancel, .submitElicitation]

  /// The blocks that the registered commands read.
  var blocks = ElicitationCommandBlocks()

  /// The system and the path of the current registration, or `nil` while
  /// detached.
  private var attachment: (system: CommandSystem, path: FocusPath)?

  /// Makes a detached mount.
  init() {}

  /// Gives the mount the newest blocks. The registration stays as it is.
  ///
  /// - Parameter blocks: The blocks of the newest update of the form.
  func update(_ blocks: ElicitationCommandBlocks) {
    self.blocks = blocks
  }

  /// Registers Cancel and Submit Answer at `path` in `system`. A mount that
  /// is attached at another place detaches from it first.
  ///
  /// - Parameters:
  ///   - system: The system to register in.
  ///   - path: The scope path to register at.
  func attach(to system: CommandSystem, at path: FocusPath) {
    if let attachment, attachment.system !== system || attachment.path != path {
      detach()
    }
    attachment = (system, path)
    system.mount(at: path, by: self) { [weak self] registry in
      registry.register(.cancel { self?.blocks.cancel() }, at: path)
      registry.register(
        .submitElicitation(isAvailable: { self?.blocks.canSubmit() ?? false }) { self?.blocks.submit() },
        at: path)
    }
  }

  /// Removes the registrations of this mount. A detached mount does nothing.
  func detach() {
    guard let attachment else { return }
    self.attachment = nil
    let path = attachment.path
    attachment.system.unmount(at: path, by: self) { registry in
      for id in Self.commandIDs {
        registry.unregister(id, at: path)
      }
    }
  }
}
