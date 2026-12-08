import AppKit
import EditorCommands

/// One command of a ``TrashList``: Put Back, Empty Trash or Delete
/// Immediately, for one target.
///
/// The command is a value, as EditorKit requires. It holds its target
/// weakly, so a registry that outlives the list does not keep the target. A
/// command with no target is unavailable.
nonisolated struct TrashCommand<Item: TrashListItem>: EditorCommands.Command {
  /// The verb of the command.
  let verb: TrashCommandVerb

  /// The target that the command acts on.
  weak let target: TrashCommandTarget<Item>?

  var id: CommandID { verb.id }

  var title: String { verb.title(noun: nil) }

  func availability(in context: CommandContext) -> Availability {
    MainActor.assumeIsolated {
      target?.availability(of: verb)
        ?? .unavailable(reason: String(localized: "The Trash is not shown.", bundle: .module))
    }
  }

  func run(in context: CommandContext) -> Bool {
    MainActor.assumeIsolated {
      target?.run(verb) ?? false
    }
  }

  /// The EditorKit definition of `verb` for `target`.
  ///
  /// - Parameters:
  ///   - verb: A verb of the Trash.
  ///   - target: The target of the commands.
  /// - Returns: The definition.
  @MainActor static func definition(of verb: TrashCommandVerb, for target: TrashCommandTarget<Item>)
    -> CommandDefinition
  {
    verb.definition { [weak target] _ in TrashCommand(verb: verb, target: target) }
  }
}

/// A trash command that a list scope of the caller registers with its own
/// closures: Move to Trash and Show Trash (``TrashCommands``).
///
/// Move to Trash does not run in a Trash. A caller can put its Trash below
/// its list scope, and a key that a command of the Trash does not take goes
/// on to the enclosing scope. So Delete on a row of the Trash, or
/// Command-Delete with no selection in the Trash, does not move the
/// selection of the list.
nonisolated struct TrashCallerCommand: EditorCommands.Command {
  /// The verb of the command.
  let verb: TrashCommandVerb

  /// The title of the command.
  let title: String

  /// Tells if the caller can run the command now, from the invocation.
  let isAvailable: @MainActor @Sendable (TrashCommandInvocation) -> Bool

  /// Gives the first responder of the window, or `nil`.
  let firstResponder: @MainActor @Sendable () -> NSResponder?

  /// Runs the command, from the invocation.
  let perform: @MainActor @Sendable (TrashCommandInvocation) -> Void

  /// The payload of the dispatch, or `nil`.
  let payload: CommandPayload?

  var id: CommandID { verb.id }

  func availability(in context: CommandContext) -> Availability {
    MainActor.assumeIsolated {
      if TextInputFocus.isEditing(firstResponder()) {
        return .textInputHasFocus
      }
      if verb == .moveToTrash, TrashListScope.contains(context.path) {
        return .unavailable(reason: String(localized: "The focus is in the Trash.", bundle: .module))
      }
      guard isAvailable(TrashCommandInvocation(context: context, payload: payload)) else {
        return .unavailable(reason: String(localized: "No item is selected.", bundle: .module))
      }
      return .available
    }
  }

  func run(in context: CommandContext) -> Bool {
    MainActor.assumeIsolated {
      guard availability(in: context).isAvailable else { return false }
      perform(TrashCommandInvocation(context: context, payload: payload))
      return true
    }
  }
}

/// One run of a trash command of the caller (``TrashCommands``): the context
/// of the run and the payload of the dispatch.
///
/// The context gives the invocation path, so a caller can act on the item of
/// the scope that runs the command (for example an inspector pane acts on its
/// own item, not on the selection of the list). The payload can name the
/// items, and then it wins over the selection.
public struct TrashCommandInvocation: Sendable {
  /// The context of the run: the invocation path and the values of the
  /// scopes on it.
  public let context: CommandContext

  /// The payload of the dispatch, or `nil`.
  public let payload: CommandPayload?

  /// Makes an invocation.
  ///
  /// - Parameters:
  ///   - context: The context of the run.
  ///   - payload: The payload of the dispatch, or `nil`.
  public init(context: CommandContext, payload: CommandPayload?) {
    self.context = context
    self.payload = payload
  }
}
