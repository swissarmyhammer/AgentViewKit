import AgentViewKitStyle
import AppKit
import EditorCommands
import EditorSwiftUI
import SwiftUI

/// One item of the Trash of the tests.
struct TrashFixtureItem: TrashListItem {
  /// The id of the item.
  let id: String

  /// The title of the item.
  let title: String

  /// The detail line of the item.
  var detail = "From: Doing"

  /// The time of the removal.
  let removedAt: Date

  /// Who removed the item, or `nil`.
  var removedBy: String?

  /// The symbol of the item.
  var symbol = EditorSymbol.tool(.delete)

  /// The accessibility identifier of the row of the item.
  var accessibilityIdentifier: String { "trash-fixture-\(id)" }
}

/// The calls of the closures of a Trash, in order, with a wait that ends at
/// the next call.
@MainActor final class TrashCallLog {
  /// One call of a closure.
  enum Call: Equatable {
    /// `putBack` with its ids.
    case putBack([String])
    /// `emptyTrash`.
    case emptyTrash
    /// `deleteImmediately` with its ids.
    case deleteImmediately([String])
    /// `loadMore`.
    case loadMore
    /// `onError` with the description of the error.
    case error(String)
  }

  /// The calls, in order.
  private(set) var calls: [Call] = []

  /// The calls that no wait has taken yet, in order.
  private var unread: [Call] = []

  /// The wait that waits for the next call, or `nil`.
  private var waiter: CheckedContinuation<Call, Never>?

  /// Records `call`, and ends the wait for it.
  ///
  /// - Parameter call: The call.
  func record(_ call: Call) {
    calls.append(call)
    guard let waiter else {
      unread.append(call)
      return
    }
    self.waiter = nil
    waiter.resume(returning: call)
  }

  /// Waits for the next call that no wait took. The wait ends at the call,
  /// not at a time.
  ///
  /// - Returns: The call.
  func next() async -> Call {
    guard unread.isEmpty else { return unread.removeFirst() }
    return await withCheckedContinuation { waiter = $0 }
  }

  /// The actions of a Trash that record each call in this log.
  ///
  /// - Parameter failure: The error that each closure throws in place of
  ///   its record, or `nil`.
  /// - Returns: The actions.
  func actions(failure: (any Error)? = nil) -> TrashListActions {
    TrashListActions(
      putBack: { ids in try self.record(.putBack(ids), unless: failure) },
      emptyTrash: { try self.record(.emptyTrash, unless: failure) },
      deleteImmediately: { ids in try self.record(.deleteImmediately(ids), unless: failure) },
      loadMore: { try self.record(.loadMore, unless: failure) },
      onError: { error in self.record(.error(String(describing: error))) })
  }

  /// Throws `failure` when there is one, else records `call`.
  ///
  /// - Parameters:
  ///   - call: The call.
  ///   - failure: The error to throw, or `nil`.
  private func record(_ call: Call, unless failure: (any Error)?) throws {
    if let failure { throw failure }
    record(call)
  }
}

/// The error of a closure of the tests that fails.
struct TrashFixtureError: Error, CustomStringConvertible {
  var description: String { "the store failed" }
}

/// A box that holds a selection for a `Binding`.
@MainActor final class SelectionBox {
  /// The selected ids.
  var ids: Set<String>

  init(_ ids: Set<String> = []) {
    self.ids = ids
  }

  /// A binding to ``ids``.
  var binding: Binding<Set<String>> {
    Binding(get: { self.ids }, set: { self.ids = $0 })
  }
}

/// The Trash of one test: three items, a selection, a call log and a
/// registry with the trash commands at the path of the caller.
@MainActor struct TrashBed {
  /// A fixed time, so no test reads the clock.
  static let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

  /// The step between the times of removal of two items, in seconds.
  static let step: TimeInterval = 60

  /// The path of the scope of the caller.
  static let callerPath = FocusPath.root(FocusSegment(kind: "boardTrash"))

  /// The items, oldest first, so the newest-first order is a change.
  static let items = [
    TrashFixtureItem(id: "old", title: "Old Task", removedAt: now),
    TrashFixtureItem(id: "middle", title: "Middle Task", removedAt: now + step, removedBy: "Alice"),
    TrashFixtureItem(id: "new", title: "New Task", removedAt: now + 2 * step),
  ]

  /// The path of the scope that holds the rows.
  static let listPath = callerPath.appending(TrashListScope.listSegment)

  /// The path of the scope of the row of `id`.
  ///
  /// - Parameter id: The id of an item.
  /// - Returns: The path below the path of the caller.
  static func rowPath(_ id: String) -> FocusPath {
    TrashListScope.rowPath(for: id, under: callerPath)
  }

  /// The log of the closures.
  let log = TrashCallLog()

  /// The selection of the store.
  let selection: SelectionBox

  /// The target of the commands.
  let target: TrashCommandTarget<TrashFixtureItem>

  /// The registry, with the scope nodes of the caller and of each row, and
  /// the trash commands at the path of the caller.
  var registry = CommandRegistry()

  /// Makes a bed.
  ///
  /// - Parameters:
  ///   - items: The items of the Trash.
  ///   - selected: The selected ids.
  ///   - responder: The first responder of the window.
  ///   - optionKey: Whether the Option key is down.
  ///   - failure: The error that each closure throws, or `nil`.
  init(
    items: [TrashFixtureItem] = Self.items, selected: Set<String> = [],
    responder: NSResponder? = nil, optionKey: Bool = false, failure: (any Error)? = nil
  ) {
    selection = SelectionBox(selected)
    target = TrashCommandTarget(
      items: items, selection: selection.binding, actions: log.actions(failure: failure),
      firstResponder: { responder }, isOptionKeyDown: { optionKey })
    registry.tree = registry.tree.merging(nil, by: .scope, at: Self.callerPath)
    registry.tree = registry.tree.merging(nil, by: .scope, at: Self.listPath)
    for item in items {
      registry.tree = registry.tree.merging(nil, by: .scope, at: Self.rowPath(item.id))
    }
    target.register(at: Self.callerPath, into: &registry)
  }

  /// The availability of `verb` at the row of `id`.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - id: The id of a row.
  /// - Returns: The availability.
  func availability(of verb: TrashCommandVerb, atRow id: String = "new") -> Availability {
    registry.availability(of: verb.id, at: Self.rowPath(id))
  }

  /// Runs `verb` at the row of `id`.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - id: The id of a row.
  /// - Returns: Whether a command took the run.
  @discardableResult func perform(_ verb: TrashCommandVerb, atRow id: String = "new") -> Bool {
    registry.perform(verb.id, at: Self.rowPath(id))
  }

  /// An editable text view: the first responder of a window whose text
  /// input has the focus.
  static func editingTextView() -> NSTextView {
    let view = NSTextView()
    view.isEditable = true
    return view
  }

  /// Presses `chord` at the row of `id`.
  ///
  /// - Parameters:
  ///   - chord: The chord of the key.
  ///   - id: The id of a row.
  /// - Returns: Whether a command took the key.
  @discardableResult func press(_ chord: KeyChord, atRow id: String = "new") -> Bool {
    registry.performKey(chord.asSequence, at: Self.rowPath(id))
  }
}
