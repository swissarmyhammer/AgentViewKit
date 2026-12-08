import AgentViewKitStyle
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorSwiftUI
import EditorTestSupport
import Observation
import SwiftUI
import Testing

/// One item of the Trash of the hosted tests.
private struct HostedTrashItem: TrashListItem {
  /// The id of the item.
  let id: String

  /// The title of the item.
  var title: String { "Task \(id)" }

  /// The detail line of the item.
  var detail: String { "From: Doing" }

  /// The time of the removal: a fixed time, so no row reads the clock for
  /// its order.
  let removedAt: Date

  /// Who removed the item.
  var removedBy: String? { "Alice" }

  /// The symbol of the item.
  var symbol: EditorSymbol { .tool(.delete) }

  /// The accessibility identifier of the row of the item.
  var accessibilityIdentifier: String { "hosted-trash-\(id)" }
}

/// The store of one test: the selection and the calls of the closures. Both
/// are observable, so each wait of a test ends at a change of the store.
@MainActor @Observable private final class HostedTrashStore {
  /// One call of a closure.
  enum Call: Equatable {
    /// `putBack` with its ids.
    case putBack([String])
    /// `loadMore`.
    case loadMore
    /// `onError`.
    case error
    /// `emptyTrash`.
    case emptyTrash
  }

  /// Runs at each call of `emptyTrash`, or `nil`.
  @ObservationIgnored var didEmptyTrash: (@MainActor () -> Void)?

  /// The selected ids.
  var selection: Set<String> {
    didSet { selectionWrites.append(selection) }
  }

  /// Each selection that the list wrote, in order.
  var selectionWrites: [Set<String>] = []

  /// The calls of the closures, in order.
  var calls: [Call] = []

  /// Whether `putBack` fails.
  @ObservationIgnored let putBackFails: Bool

  init(selection: Set<String> = [], putBackFails: Bool = false) {
    self.selection = selection
    self.putBackFails = putBackFails
  }

  /// A binding to ``selection``.
  var binding: Binding<Set<String>> {
    Binding(get: { self.selection }, set: { self.selection = $0 })
  }

  /// The closures of the Trash, which record each call.
  var actions: TrashListActions {
    TrashListActions(
      putBack: { ids in
        if self.putBackFails { throw CocoaError(.featureUnsupported) }
        self.calls.append(.putBack(ids))
      },
      emptyTrash: {
        self.calls.append(.emptyTrash)
        self.didEmptyTrash?()
      },
      deleteImmediately: { _ in }, loadMore: { self.calls.append(.loadMore) },
      onError: { _ in self.calls.append(.error) })
  }
}

/// The window of one test: a Trash in the command scope of its caller, under
/// the key router of EditorKit.
@MainActor private struct TrashBed {
  /// The path of the scope of the caller.
  static let callerPath = FocusPath.root(FocusSegment(kind: "hostedTrash"))

  /// The items, oldest first.
  static let items = [
    HostedTrashItem(id: "1", removedAt: Date(timeIntervalSinceReferenceDate: 0)),
    HostedTrashItem(id: "2", removedAt: Date(timeIntervalSinceReferenceDate: 60)),
    HostedTrashItem(id: "3", removedAt: Date(timeIntervalSinceReferenceDate: 120)),
  ]

  /// The path of the scope of the row of `id`.
  ///
  /// - Parameter id: The id of an item.
  /// - Returns: The path.
  static func rowPath(_ id: String) -> FocusPath {
    TrashListScope.rowPath(for: id, under: callerPath)
  }

  /// The store of the test.
  let store: HostedTrashStore

  /// The window.
  let window: CommandWindow

  /// Mounts a Trash of `items` under the key router, and waits for the
  /// beacons of its rows.
  ///
  /// - Parameters:
  ///   - items: The items.
  ///   - store: The store of the test.
  ///   - hasMore: Whether the store has more items.
  init(
    items: [HostedTrashItem] = Self.items, store: HostedTrashStore = HostedTrashStore(), hasMore: Bool = false
  ) async throws {
    self.store = store
    let system = CommandSystem()
    let beacons = [Self.callerPath] + items.map { Self.rowPath($0.id) }
    window = try await CommandWindow(system: system, beacons: beacons) {
      KeyRoutedRoot(
        system: system, segments: [Self.callerPath.segments[0]],
        content: TrashList(items: items, selection: store.binding, hasMore: hasMore, actions: store.actions)
          .trashListReferenceDate(Date(timeIntervalSinceReferenceDate: 0)))
    }
  }

  /// The harness of the window.
  var harness: HostedViewHarness<AnyView> { window.harness }

  /// Gives the focus to the row of `id`, which is not selected, and waits
  /// until the list selects it. The list and the key router read the same
  /// focused path, so the router routes at the row from then on.
  ///
  /// - Parameter id: The id of an item that is not selected.
  /// - Throws: The error of `#require` when the focus does not move.
  func focus(row id: String) async throws {
    try #require(window.system.geometry.requestFocus(at: Self.rowPath(id)))
    await ObservationWait.until { store.selection == [id] }
  }

  /// Runs `chord` at the focused row, as the key router of the window runs
  /// it. The harness sends a key straight to the window, past the
  /// key-equivalent monitor that routes a Command chord, so the test gives
  /// the chord to the registry at the focused path of the window.
  ///
  /// - Parameter chord: The chord of the key.
  func pressAtTheFocusedRow(_ chord: KeyChord) {
    guard let path = window.system.geometry.focusedPath(in: harness.window) else {
      Issue.record("No scope of the window has the focus.")
      return
    }
    window.system.registry.performKey(chord.asSequence, at: path)
  }
}

/// Checks a mounted ``TrashList``: the empty state, the rows, the clicks, the
/// keys at the path of the caller, the alert and the next page.
@Suite(.serialized, .hostedSerially) @MainActor struct TrashListHostedTests {
  @Test func anEmptyTrashShowsTheEmptyState() async throws {
    let bed = try await TrashBed(items: [])
    defer { bed.harness.close() }

    let empty = bed.harness.element(identifier: TrashListScope.emptyIdentifier)

    #expect(empty?.label?.contains("Trash Is Empty") == true)
  }

  @Test func eachItemHasARowWithItsIdentifier() async throws {
    let bed = try await TrashBed()
    defer { bed.harness.close() }

    let rows = TrashBed.items.map { bed.harness.element(identifier: $0.accessibilityIdentifier) }

    #expect(rows.allSatisfy { $0 != nil })
  }

  @Test func thePressOfARowSelectsIt() async throws {
    let bed = try await TrashBed(store: HostedTrashStore(selection: ["1"]))
    defer { bed.harness.close() }

    _ = try bed.harness.perform(.press, on: TrashBed.items[1].accessibilityIdentifier)

    #expect(bed.store.selection == ["2"])
  }

  @Test func aCommandClickAddsARow() async throws {
    let bed = try await TrashBed(store: HostedTrashStore(selection: ["1"]))
    defer { bed.harness.close() }

    try await bed.harness.sendClick(identifier: TrashBed.items[2].accessibilityIdentifier, modifiers: .command)
    await ObservationWait.until { bed.store.selection == ["1", "3"] }

    #expect(bed.store.selectionWrites == [["1", "3"]], "\(bed.store.selectionWrites)")
  }

  @Test func aShiftClickAddsARange() async throws {
    let bed = try await TrashBed(store: HostedTrashStore(selection: ["3"]))
    defer { bed.harness.close() }

    try await bed.harness.sendClick(identifier: TrashBed.items[0].accessibilityIdentifier, modifiers: .shift)
    await ObservationWait.until { bed.store.selection.count == TrashBed.items.count }

    #expect(bed.store.selection == ["1", "2", "3"])
  }

  @Test func commandDeleteOnARowPutsBackTheSelection() async throws {
    let bed = try await TrashBed()
    defer { bed.harness.close() }
    try await bed.focus(row: "1")

    bed.pressAtTheFocusedRow(TrashCommandVerb.putBack.chords[0])
    await ObservationWait.until { !bed.store.calls.isEmpty }

    #expect(bed.store.calls == [.putBack(["1"])])
  }

  @Test func aFailureGoesToTheCallerWithNoAlert() async throws {
    let bed = try await TrashBed(store: HostedTrashStore(putBackFails: true))
    defer { bed.harness.close() }
    try await bed.focus(row: "1")

    bed.pressAtTheFocusedRow(TrashCommandVerb.putBack.chords[0])
    await ObservationWait.until { !bed.store.calls.isEmpty }
    bed.harness.render()

    #expect(bed.store.calls == [.error])
    #expect(bed.harness.window.attachedSheet == nil)
  }

  @Test func emptyTrashShowsTheAlertWithCancelAsTheDefaultButton() async throws {
    let bed = try await TrashBed()
    defer { bed.harness.close() }
    try await bed.focus(row: "1")

    let outcome = await Self.firstOutcome(in: bed) {
      bed.pressAtTheFocusedRow(TrashCommandVerb.emptyTrash.chords[0])
    }
    await RunLoopBlockFence.afterPendingBlocks()
    bed.harness.render()

    #expect(outcome == .sheet, "Empty Trash ran with no alert.")
    #expect(Self.defaultButton(of: bed.harness.window)?.title == TrashConfirmation.cancelTitle)
  }

  /// What ended the wait of an alert.
  private enum AlertOutcome: Equatable {
    /// The window began a sheet: the alert.
    case sheet

    /// The `emptyTrash` closure ran before any sheet: the Trash emptied with
    /// no alert.
    case emptiedWithNoAlert
  }

  /// Runs `press`, and waits for the first of two events: the window begins
  /// a sheet, or the `emptyTrash` closure runs. Both ends are events, not a
  /// time, so a defect that empties the Trash with no alert ends the wait
  /// and fails the test, and does not hang it.
  ///
  /// - Parameters:
  ///   - bed: The window of the test.
  ///   - press: Runs the key.
  /// - Returns: The first event.
  private static func firstOutcome(in bed: TrashBed, press: () -> Void) async -> AlertOutcome {
    let (events, event) = AsyncStream<AlertOutcome>.makeStream()
    let observer = NotificationCenter.default.addObserver(
      forName: NSWindow.willBeginSheetNotification, object: bed.harness.window, queue: .main
    ) { _ in event.yield(.sheet) }
    defer { NotificationCenter.default.removeObserver(observer) }
    bed.store.didEmptyTrash = { event.yield(.emptiedWithNoAlert) }
    press()
    var first = events.makeAsyncIterator()
    return await first.next() ?? .emptiedWithNoAlert
  }

  @Test func theLastRowOfAPageLoadsTheNextPage() async throws {
    let bed = try await TrashBed(hasMore: true)
    defer { bed.harness.close() }

    await ObservationWait.until { !bed.store.calls.isEmpty }

    #expect(bed.store.calls == [.loadMore])
  }

  /// The button of the alert of `window` that Return presses.
  ///
  /// - Parameter window: The window of the Trash.
  /// - Returns: The default button of its sheet, or `nil` with no sheet.
  private static func defaultButton(of window: NSWindow) -> NSButton? {
    guard let content = window.attachedSheet?.contentView else { return nil }
    return buttons(in: content).first { $0.keyEquivalent == "\r" }
  }

  /// Each button in `view` and in its subviews.
  ///
  /// - Parameter view: A view.
  /// - Returns: The buttons.
  private static func buttons(in view: NSView) -> [NSButton] {
    ((view as? NSButton).map { [$0] } ?? []) + view.subviews.flatMap(buttons(in:))
  }
}
