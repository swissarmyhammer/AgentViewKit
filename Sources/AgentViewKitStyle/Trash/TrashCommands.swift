import AppKit
import EditorCommands

/// The trash commands that a list scope of the caller registers with its own
/// closures: Move to Trash and Show Trash.
///
/// A list of sessions, of tasks, of skills or of another kind of item
/// registers Move to Trash at its own command scope path, with the noun of
/// its items and the closure of its store. A Trash (``TrashList``) registers
/// Put Back at a deeper path, so Command-Delete is Move to Trash in the list
/// and Put Back in the Trash. To remove a command, call
/// `CommandRegistry.unregister(_:at:)` with the id of its verb: it removes
/// each key of the command too.
public enum TrashCommands {
  /// Registers Move to Trash at `path`, with Command-Delete and Delete.
  ///
  /// While a text input edits, the command does not run, so Delete deletes
  /// text and Command-Delete deletes to the start of the line. A list does
  /// not need to know the text inputs of its window. In a Trash below the
  /// list, the command does not run and does not show, so Delete on a row of
  /// the Trash moves nothing.
  ///
  /// - Parameters:
  ///   - noun: The noun of the items of the list, such as "Session", "Task",
  ///     "Skill", "Agent", "Rule", "MCP Server" or "Marketplace", or `nil`
  ///     for the Finder title "Move to Trash".
  ///   - path: The command scope path of the list.
  ///   - registry: The registry to register into.
  ///   - contextMenuGroup: The context menu group of the command in the
  ///     menus of the caller. Finder puts Move to Trash in its own last
  ///     group. ``TrashCommandVerb/defaultContextMenuGroup`` by default.
  ///   - isAvailable: Tells if the list has a selection to move.
  ///   - firstResponder: Gives the first responder of the window of the
  ///     list. The first responder of the key window by default.
  ///   - perform: Moves the selection of the list to the Trash.
  public static func registerMoveToTrash(
    noun: String?, at path: FocusPath, into registry: inout CommandRegistry,
    contextMenuGroup: Int = TrashCommandVerb.defaultContextMenuGroup,
    isAvailable: @escaping @MainActor @Sendable () -> Bool,
    firstResponder: @escaping @MainActor @Sendable () -> NSResponder? = { NSApp?.keyWindow?.firstResponder },
    perform: @escaping @MainActor @Sendable () -> Void
  ) {
    register(
      .moveToTrash, noun: noun, at: path, into: &registry, contextMenuGroup: contextMenuGroup,
      availability: { _ in selection(isAvailable()) }, firstResponder: firstResponder, perform: { _ in perform() })
  }

  /// Registers Move to Trash at `path`, with Command-Delete and Delete, and
  /// gives each run of the command to the caller with its invocation: the
  /// invocation path (where the user ran it) and the payload of the
  /// dispatch (``TrashCommandInvocation``).
  ///
  /// Use this form when the command acts on something other than the
  /// selection of the list: an inspector pane on its own item, or a payload
  /// that names the items. The rules of the form with no invocation apply.
  /// Give both closures the invocation, or use the form with neither.
  ///
  /// - Parameters:
  ///   - noun: The noun of the items of the list, or `nil` for the Finder
  ///     title "Move to Trash".
  ///   - path: The command scope path of the list.
  ///   - registry: The registry to register into.
  ///   - contextMenuGroup: The context menu group of the command in the
  ///     menus of the caller. ``TrashCommandVerb/defaultContextMenuGroup``
  ///     by default.
  ///   - isAvailable: Tells if the invocation has items to move.
  ///   - firstResponder: Gives the first responder of the window of the
  ///     list. The first responder of the key window by default.
  ///   - perform: Moves the items of the invocation to the Trash.
  public static func registerMoveToTrash(
    noun: String?, at path: FocusPath, into registry: inout CommandRegistry,
    contextMenuGroup: Int = TrashCommandVerb.defaultContextMenuGroup,
    isAvailable: @escaping @MainActor @Sendable (TrashCommandInvocation) -> Bool,
    firstResponder: @escaping @MainActor @Sendable () -> NSResponder? = { NSApp?.keyWindow?.firstResponder },
    perform: @escaping @MainActor @Sendable (TrashCommandInvocation) -> Void
  ) {
    register(
      .moveToTrash, noun: noun, at: path, into: &registry, contextMenuGroup: contextMenuGroup,
      availability: { selection(isAvailable($0)) }, firstResponder: firstResponder, perform: perform)
  }

  /// Registers Move to Trash at `path`, as the form with the invocation does,
  /// with an availability that the caller gives with its own reason.
  ///
  /// Use this form when Move to Trash can be unavailable for a reason other
  /// than no selection, for example while the host gives no actions. The
  /// rules of the other forms apply first: the command is unavailable while
  /// a text input edits, and in a Trash.
  ///
  /// - Parameters:
  ///   - noun: The noun of the items of the list, or `nil` for the Finder
  ///     title "Move to Trash".
  ///   - path: The command scope path of the list.
  ///   - registry: The registry to register into.
  ///   - contextMenuGroup: The context menu group of the command in the
  ///     menus of the caller. ``TrashCommandVerb/defaultContextMenuGroup``
  ///     by default.
  ///   - availability: Gives the availability of the invocation, with the
  ///     reason of the caller when it is `.unavailable(reason:)`.
  ///   - firstResponder: Gives the first responder of the window of the
  ///     list. The first responder of the key window by default.
  ///   - perform: Moves the items of the invocation to the Trash.
  public static func registerMoveToTrash(
    noun: String?, at path: FocusPath, into registry: inout CommandRegistry,
    contextMenuGroup: Int = TrashCommandVerb.defaultContextMenuGroup,
    availability: @escaping @MainActor @Sendable (TrashCommandInvocation) -> Availability,
    firstResponder: @escaping @MainActor @Sendable () -> NSResponder? = { NSApp?.keyWindow?.firstResponder },
    perform: @escaping @MainActor @Sendable (TrashCommandInvocation) -> Void
  ) {
    register(
      .moveToTrash, noun: noun, at: path, into: &registry, contextMenuGroup: contextMenuGroup,
      availability: availability, firstResponder: firstResponder, perform: perform)
  }

  /// Registers Show Trash at `path`. It has no default key.
  ///
  /// - Parameters:
  ///   - path: The command scope path of the caller.
  ///   - registry: The registry to register into.
  ///   - availability: Gives the availability of Show Trash, with the reason
  ///     of the caller when it is `.unavailable(reason:)`, for example while
  ///     the host gives no view actions. Always available by default.
  ///   - perform: Shows the Trash of the caller.
  public static func registerShowTrash(
    at path: FocusPath, into registry: inout CommandRegistry,
    availability: @escaping @MainActor @Sendable (TrashCommandInvocation) -> Availability = { _ in .available },
    perform: @escaping @MainActor @Sendable () -> Void
  ) {
    register(
      .showTrash, noun: nil, at: path, into: &registry, contextMenuGroup: TrashCommandVerb.defaultContextMenuGroup,
      availability: availability, firstResponder: { nil }, perform: { _ in perform() })
  }

  /// The availability of a command that acts on the selection.
  ///
  /// - Parameter hasSelection: Whether the caller has items to act on.
  /// - Returns: Available, or unavailable with the reason "No item is
  ///   selected.".
  private static func selection(_ hasSelection: Bool) -> Availability {
    hasSelection ? .available : .unavailable(reason: String(localized: "No item is selected.", bundle: .module))
  }

  /// Registers a command of the caller at `path`, with the keys of its verb.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - noun: The noun of the items of the caller, or `nil`.
  ///   - path: The command scope path of the caller.
  ///   - registry: The registry to register into.
  ///   - contextMenuGroup: The context menu group of the command.
  ///   - availability: Gives the availability of the invocation, with the
  ///     reason of the caller.
  ///   - firstResponder: Gives the first responder of the window.
  ///   - perform: Runs the command.
  private static func register(
    _ verb: TrashCommandVerb, noun: String?, at path: FocusPath, into registry: inout CommandRegistry,
    contextMenuGroup: Int,
    availability: @escaping @MainActor @Sendable (TrashCommandInvocation) -> Availability,
    firstResponder: @escaping @MainActor @Sendable () -> NSResponder?,
    perform: @escaping @MainActor @Sendable (TrashCommandInvocation) -> Void
  ) {
    let title = verb.title(noun: noun)
    let isVisible: @Sendable (CommandContext) -> Bool = { context in
      verb != .moveToTrash || !TrashListScope.contains(context.path)
    }
    let definition = verb.definition(noun: noun, contextMenuGroup: contextMenuGroup, isVisible: isVisible) {
      payload in
      TrashCallerCommand(
        verb: verb, title: title, availability: availability, firstResponder: firstResponder, perform: perform,
        payload: payload)
    }
    verb.register(definition, at: path, into: &registry)
  }
}
