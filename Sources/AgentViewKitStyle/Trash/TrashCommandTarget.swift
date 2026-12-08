import AppKit
import EditorCommands
import Observation
import SwiftUI

/// The live values of one Trash that its commands read: the items, the
/// selection of the store, the closures of the caller, and the alert that
/// waits for the user.
///
/// A ``TrashList`` makes one target, writes the values of the caller to it on
/// each update, and registers the commands of the target at the command scope
/// path of the caller. The target keeps no state of the store: the items and
/// the closures are the ones of the caller, and the selection is a binding to
/// the store. The one state of its own is the alert that waits
/// (``pendingConfirmation``).
///
/// A caller that shows its own Trash rows uses a target with no list: it
/// registers the target at its path (``register(at:into:)``) and shows the
/// alert of ``pendingConfirmation``.
@MainActor @Observable public final class TrashCommandTarget<Item: TrashListItem> {
  /// The items of the Trash, the newest removal first.
  @ObservationIgnored public private(set) var orderedItems: [Item]

  /// The items of the Trash. A write puts them in list order
  /// (``orderedItems``), and a read gives that order.
  @ObservationIgnored public var items: [Item] {
    get { orderedItems }
    set { orderedItems = newValue.newestFirst }
  }

  /// The selection of the store: the ids of the selected items.
  @ObservationIgnored public var selection: Binding<Set<String>>

  /// The closures of the caller.
  @ObservationIgnored public var actions: TrashListActions

  /// Gives the first responder of the window of the Trash, or `nil`. While
  /// it is a text input that edits, no command runs, so each key keeps its
  /// text meaning.
  @ObservationIgnored public var firstResponder: @MainActor () -> NSResponder?

  /// Tells if the Option key is down. Empty Trash with the Option key down
  /// shows no alert, as in Finder.
  @ObservationIgnored public var isOptionKeyDown: @MainActor () -> Bool

  /// The alert that waits for the user, or `nil`.
  public private(set) var pendingConfirmation: TrashConfirmation?

  /// Makes a target.
  ///
  /// - Parameters:
  ///   - items: The items of the Trash, in any order.
  ///   - selection: The selection of the store.
  ///   - actions: The closures of the caller.
  ///   - firstResponder: Gives the first responder of the window of the
  ///     Trash. The first responder of the key window by default. A
  ///     ``TrashList`` gives the first responder of its own window.
  ///   - isOptionKeyDown: Tells if the Option key is down. The modifier keys
  ///     of the current event by default.
  public init(
    items: [Item], selection: Binding<Set<String>>, actions: TrashListActions,
    firstResponder: @escaping @MainActor () -> NSResponder? = { NSApp?.keyWindow?.firstResponder },
    isOptionKeyDown: @escaping @MainActor () -> Bool = { NSEvent.modifierFlags.contains(.option) }
  ) {
    orderedItems = items.newestFirst
    self.selection = selection
    self.actions = actions
    self.firstResponder = firstResponder
    self.isOptionKeyDown = isOptionKeyDown
  }

  /// The selected items, in list order. An id of the selection that names
  /// no item of the list selects nothing.
  public var selectedItems: [Item] {
    let selected = selection.wrappedValue
    return orderedItems.filter { selected.contains($0.id) }
  }

  /// Changes the selection for a click on the row of `id`, as a list of the
  /// Mac does.
  ///
  /// A click selects only the row. A Command-click adds the row, or removes
  /// it when it is selected. A Shift-click adds the rows from the nearest
  /// selected row to this row.
  ///
  /// - Parameters:
  ///   - id: The id of the clicked row.
  ///   - modifiers: The modifier keys of the click.
  public func select(_ id: String, modifiers: EventModifiers) {
    let current = selection.wrappedValue
    if modifiers.contains(.command) {
      selection.wrappedValue = current.symmetricDifference([id])
    } else if modifiers.contains(.shift) {
      selection.wrappedValue = current.union(rows(from: current, to: id))
    } else {
      selection.wrappedValue = [id]
    }
  }

  /// Runs the action of the alert that waits, and ends the alert. With no
  /// alert, the call does nothing.
  public func confirmPending() {
    guard let pendingConfirmation else { return }
    confirm(pendingConfirmation)
  }

  /// Runs the action of `confirmation`, and ends the alert.
  ///
  /// - Parameter confirmation: The alert that the user confirmed.
  public func confirm(_ confirmation: TrashConfirmation) {
    pendingConfirmation = nil
    switch confirmation.action {
    case .emptyTrash:
      start(actions.emptyTrash)
    case .deleteImmediately(let ids):
      let delete = actions.deleteImmediately
      start { try await delete(ids) }
    }
  }

  /// Ends the alert that waits, and runs nothing.
  public func cancelPending() {
    pendingConfirmation = nil
  }

  /// Registers Put Back, Empty Trash and Delete Immediately at `path`, with
  /// their keys, and the commands of a Command-click and a Shift-click on a
  /// row (``TrashClickCommand``). The commands hold the target weakly.
  ///
  /// - Parameters:
  ///   - path: The command scope path of the caller.
  ///   - registry: The registry to register into.
  public func register(at path: FocusPath, into registry: inout CommandRegistry) {
    for verb in TrashCommandVerb.listVerbs {
      verb.register(TrashCommand.definition(of: verb, for: self), at: path, into: &registry)
    }
    for click in TrashClickCommand<Item>.Click.allCases {
      registry.register(TrashClickCommand.definition(of: click, for: self), at: path)
    }
  }

  /// Removes Put Back, Empty Trash and Delete Immediately from `path`, with
  /// their keys, and the commands of the clicks on a row.
  ///
  /// - Parameters:
  ///   - path: The command scope path of the caller.
  ///   - registry: The registry to remove the commands from.
  public static func unregister(at path: FocusPath, from registry: inout CommandRegistry) {
    for verb in TrashCommandVerb.listVerbs {
      registry.unregister(verb.id, at: path)
    }
    for click in TrashClickCommand<Item>.Click.allCases {
      registry.unregister(click.id, at: path)
    }
  }

  /// Tells if `verb` can run now.
  ///
  /// - Parameter verb: A verb of the Trash.
  /// - Returns: `.available`, or `.unavailable` with the reason.
  func availability(of verb: TrashCommandVerb) -> Availability {
    if TextInputFocus.isEditing(firstResponder()) {
      return .textInputHasFocus
    }
    switch verb {
    case .putBack, .deleteImmediately:
      return selectedItems.isEmpty
        ? .unavailable(reason: String(localized: "No item is selected.", bundle: .module)) : .available
    case .emptyTrash:
      return orderedItems.isEmpty
        ? .unavailable(reason: String(localized: "The Trash is empty.", bundle: .module)) : .available
    case .moveToTrash, .showTrash:
      return .unavailable(reason: String(localized: "The Trash does not run this command.", bundle: .module))
    }
  }

  /// Runs `verb`: Put Back calls the caller at once, and Delete Immediately
  /// and Empty Trash show their alert first.
  ///
  /// - Parameter verb: A verb of the Trash.
  /// - Returns: `true` when the verb ran.
  func run(_ verb: TrashCommandVerb) -> Bool {
    guard availability(of: verb).isAvailable else { return false }
    switch verb {
    case .putBack:
      let ids = selectedItems.map(\.id)
      let putBack = actions.putBack
      start { try await putBack(ids) }
    case .deleteImmediately:
      pendingConfirmation = .deleteImmediately(selectedItems)
    case .emptyTrash:
      emptyTrash()
    case .moveToTrash, .showTrash:
      return false
    }
    return true
  }

  /// Makes a target with no item, no selection and closures that do
  /// nothing. A ``TrashList`` makes one, and its mount writes the values of
  /// the caller to it before a command can run.
  convenience init() {
    self.init(
      items: [], selection: .constant([]),
      actions: TrashListActions(
        putBack: { _ in }, emptyTrash: {}, deleteImmediately: { _ in }, onError: { _ in }))
  }

  /// Loads the next page of items with the `loadMore` closure of the
  /// caller, and gives a failure to the caller. A ``TrashList`` calls it
  /// when its last row shows.
  public func loadMore() async {
    await actions.report(actions.loadMore)
  }

  /// Empties the Trash at once while the Option key is down, else shows the
  /// alert of Empty Trash.
  private func emptyTrash() {
    guard isOptionKeyDown() else {
      pendingConfirmation = .emptyTrash
      return
    }
    start(actions.emptyTrash)
  }

  /// Starts a closure of the caller, and gives its failure to the caller.
  ///
  /// A command runs at once and gives back whether it ran, so the closure of
  /// the caller runs in a task of its own.
  ///
  /// - Parameter call: The closure.
  private func start(_ call: @escaping @MainActor () async throws -> Void) {
    let actions = actions
    Task { await actions.report(call) }
  }

  /// The ids from the selected row nearest to `id` to `id`, in list order.
  ///
  /// - Parameters:
  ///   - selected: The selected ids.
  ///   - id: The id of the clicked row.
  /// - Returns: The ids of the rows between the two, both included, or `id`
  ///   alone with no selected row.
  private func rows(from selected: Set<String>, to id: String) -> [String] {
    let ids = orderedItems.map(\.id)
    guard let clicked = ids.firstIndex(of: id),
      let nearest = ids.indices.filter({ selected.contains(ids[$0]) }).min(by: {
        abs($0 - clicked) < abs($1 - clicked)
      })
    else { return [id] }
    return Array(ids[min(nearest, clicked)...max(nearest, clicked)])
  }
}

extension Availability {
  /// The availability of a trash command while a text input has the focus:
  /// the key keeps its text meaning.
  static var textInputHasFocus: Availability {
    .unavailable(reason: String(localized: "The focus is in a text input.", bundle: .module))
  }
}
