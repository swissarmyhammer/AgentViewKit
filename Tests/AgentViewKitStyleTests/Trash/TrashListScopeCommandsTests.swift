import AgentViewKitStyle
import AppKit
import EditorCommands
import Testing

/// The list of one test: a list scope with Move to Trash and Show Trash, and
/// a count of the runs of each one.
@MainActor private final class ListBed {
  /// The path of the scope of the list of the caller.
  static let listPath = FocusPath.root(FocusSegment(kind: "taskList"))

  /// The path of a row of the list.
  static let rowPath = listPath.appending(FocusSegment(kind: "task", id: "t1"))

  /// The registry.
  var registry = CommandRegistry()

  /// The number of runs of Move to Trash.
  var moves = 0

  /// The number of runs of Show Trash.
  var shows = 0

  /// The first responder of the window of the list.
  let responder: NSResponder?

  /// Registers the two commands of a list.
  ///
  /// - Parameters:
  ///   - noun: The noun of the items of the list, or `nil` for none.
  ///   - hasSelection: Whether the list has a selection.
  ///   - responder: The first responder of the window.
  init(noun: String? = "Task", hasSelection: Bool = true, responder: NSResponder? = nil) {
    self.responder = responder
    registry.tree = registry.tree.merging(nil, by: .scope, at: Self.listPath)
    registry.tree = registry.tree.merging(nil, by: .scope, at: Self.rowPath)
    TrashCommands.registerMoveToTrash(
      noun: noun, at: Self.listPath, into: &registry, isAvailable: { hasSelection },
      firstResponder: { [unowned self] in self.responder }, perform: { [unowned self] in moves += 1 })
    TrashCommands.registerShowTrash(at: Self.listPath, into: &registry) { [unowned self] in shows += 1 }
  }

  /// Registers the commands of a Trash at a scope below the list, as a
  /// caller does that shows its Trash in its list.
  ///
  /// - Parameters:
  ///   - target: The target of the Trash.
  ///   - id: The id of a row of the Trash.
  /// - Returns: The path of that row.
  func mountTrash(_ target: TrashCommandTarget<TrashFixtureItem>, row id: String) -> FocusPath {
    let trashPath = Self.listPath.appending(FocusSegment(kind: "taskTrash"))
    let row = TrashListScope.rowPath(for: id, under: trashPath)
    for path in [trashPath, trashPath.appending(TrashListScope.listSegment), row] {
      registry.tree = registry.tree.merging(nil, by: .scope, at: path)
    }
    target.register(at: trashPath, into: &registry)
    return row
  }
}

/// Checks the commands that a list scope of the caller registers: Move to
/// Trash with its noun and its two keys, and Show Trash.
@Suite @MainActor struct TrashListScopeCommandsTests {
  @Test(arguments: TrashCommandVerb.moveToTrash.chords) func eachKeyOfMoveToTrashRunsIt(chord: KeyChord) {
    let bed = ListBed()

    bed.registry.performKey(chord.asSequence, at: ListBed.rowPath)

    #expect(bed.moves == 1)
  }

  @Test func moveToTrashHasTwoKeys() {
    #expect(TrashCommandVerb.moveToTrash.chords.count == 2)
  }

  /// A production change that fails this test: the menu title of Move to
  /// Trash has the noun. A menu title has no noun, as in Finder.
  @Test func theMenuTitleOfMoveToTrashHasNoNoun() {
    let bed = ListBed()

    let row = bed.registry.row(of: TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath)

    #expect(row?.title == "Move to Trash")
  }

  /// A production change that fails this test: the palette title of Move to
  /// Trash does not name the noun of the caller.
  @Test func thePaletteTitleOfMoveToTrashHasTheNoun() {
    let bed = ListBed()

    let row = bed.registry.row(of: TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath)

    #expect(row?.paletteTitle == "Move Task to Trash")
  }

  /// A production change that fails this test: with no noun, the menu or
  /// the palette shows a title that is not the Finder title.
  @Test func withNoNounTheMenuAndThePaletteShowMoveToTrash() {
    let bed = ListBed(noun: nil)

    let row = bed.registry.row(of: TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath)

    #expect(row?.title == "Move to Trash")
    #expect((row?.paletteTitle ?? row?.title) == "Move to Trash")
  }

  @Test func moveToTrashNeedsTheAnswerOfTheCaller() {
    let bed = ListBed(hasSelection: false)

    #expect(!bed.registry.availability(of: TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath).isAvailable)
  }

  @Test func moveToTrashDoesNotRunInATextInput() {
    let bed = ListBed(responder: TrashBed.editingTextView())

    #expect(!bed.registry.availability(of: TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath).isAvailable)
  }

  @Test func showTrashRunsTheClosureOfTheCaller() {
    let bed = ListBed()

    _ = bed.registry.perform(TrashCommandVerb.showTrash.id, at: ListBed.rowPath)

    #expect(bed.shows == 1)
  }

  @Test func deleteInATrashBelowTheListMovesNothing() {
    let bed = ListBed()
    let trashRow = TrashListScope.rowPath(for: "t9", under: ListBed.listPath)
    bed.registry.tree = bed.registry.tree.merging(nil, by: .scope, at: trashRow)

    bed.registry.performKey(KeyChord.delete.asSequence, at: trashRow)

    #expect(bed.moves == 0)
  }

  @Test func moveToTrashDoesNotShowInATrashBelowTheList() {
    let bed = ListBed()
    let trashRow = TrashListScope.rowPath(for: "t9", under: ListBed.listPath)
    bed.registry.tree = bed.registry.tree.merging(nil, by: .scope, at: trashRow)

    #expect(bed.registry.row(of: TrashCommandVerb.moveToTrash.id, at: trashRow)?.isVisible == false)
  }

  @Test func commandDeleteInATrashBelowTheListPutsBack() async {
    let list = ListBed()
    let trash = TrashBed(selected: ["old"])
    let row = list.mountTrash(trash.target, row: "old")

    list.registry.performKey(TrashCommandVerb.putBack.chords[0].asSequence, at: row)

    #expect(await trash.log.next() == .putBack(["old"]))
  }

  @Test func commandDeleteInATrashWithNoSelectionMovesNothing() {
    let list = ListBed()
    let trash = TrashBed()
    let row = list.mountTrash(trash.target, row: "old")

    list.registry.performKey(TrashCommandVerb.putBack.chords[0].asSequence, at: row)

    #expect(list.moves == 0)
  }

  @Test func unregisterRemovesTheKeysOfMoveToTrash() {
    let bed = ListBed()

    bed.registry.unregister(TrashCommandVerb.moveToTrash.id, at: ListBed.listPath)

    #expect(!bed.registry.performKey(KeyChord.delete.asSequence, at: ListBed.rowPath))
  }

  // MARK: - The invocation

  /// A production change that fails this test: Move to Trash gives the
  /// caller no path or no payload, so an inspector pane cannot act on its own
  /// item, and a payload cannot name the items.
  @Test func moveToTrashGivesThePathAndThePayloadOfTheRun() {
    var registry = CommandRegistry()
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.listPath)
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.rowPath)
    var asked: [TrashCommandInvocation] = []
    var runs: [TrashCommandInvocation] = []
    TrashCommands.registerMoveToTrash(
      noun: nil, at: ListBed.listPath, into: &registry, isAvailable: { asked.append($0); return true },
      firstResponder: { nil }, perform: { runs.append($0) })
    let payload = CommandPayload(values: ["tasks": ["t1", "t2"]])

    #expect(registry.perform(TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath, payload: payload))

    #expect(runs.count == 1)
    #expect(runs.first?.context.path == ListBed.rowPath)
    #expect(runs.first?.payload?.value(for: "tasks") as? [String] == ["t1", "t2"])
    #expect(asked.last?.payload?.value(for: "tasks") as? [String] == ["t1", "t2"])
  }

  /// A production change that fails this test: the answer of the caller
  /// for one invocation does not decide the availability, so a payload with
  /// no items can still run Move to Trash.
  @Test func moveToTrashAsksTheCallerForEachInvocation() {
    var registry = CommandRegistry()
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.listPath)
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.rowPath)
    var runs = 0
    TrashCommands.registerMoveToTrash(
      noun: nil, at: ListBed.listPath, into: &registry,
      isAvailable: { ($0.payload?.value(for: "tasks") as? [String])?.isEmpty == false },
      firstResponder: { nil }, perform: { _ in runs += 1 })

    #expect(!registry.perform(
      TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath, payload: CommandPayload(values: ["tasks": [String]()])))
    #expect(registry.perform(
      TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath, payload: CommandPayload(values: ["tasks": ["t1"]])))
    #expect(runs == 1)
  }

  /// A production change that fails this test: a key of Move to Trash gives
  /// the new form a wrong path or a stale payload.
  @Test func aKeyGivesTheInvocationPathAndNoPayload() {
    var registry = CommandRegistry()
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.listPath)
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.rowPath)
    var runs: [TrashCommandInvocation] = []
    TrashCommands.registerMoveToTrash(
      noun: nil, at: ListBed.listPath, into: &registry, isAvailable: { _ in true },
      firstResponder: { nil }, perform: { runs.append($0) })

    #expect(registry.performKey(KeyChord.delete.asSequence, at: ListBed.rowPath))

    #expect(runs.count == 1)
    #expect(runs.first?.context.path == ListBed.rowPath)
    #expect(runs.first?.payload == nil)
  }

  /// A production change that fails this test: the form with the invocation
  /// skips the rule that Move to Trash does not run in a Trash below the
  /// list.
  @Test func theInvocationFormDoesNotRunInATrashBelowTheList() {
    var registry = CommandRegistry()
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.listPath)
    let trashRow = TrashListScope.rowPath(for: "t9", under: ListBed.listPath)
    registry.tree = registry.tree.merging(nil, by: .scope, at: trashRow)
    var runs = 0
    TrashCommands.registerMoveToTrash(
      noun: nil, at: ListBed.listPath, into: &registry, isAvailable: { _ in true },
      firstResponder: { nil }, perform: { _ in runs += 1 })

    registry.performKey(KeyChord.delete.asSequence, at: trashRow)

    #expect(runs == 0)
  }

  // MARK: - The context menu group

  /// A production change that fails this test: Move to Trash ignores the
  /// context menu group of the caller, so it shows in the group of other
  /// commands (KanbanViewKit puts it in its own last group, as Finder does).
  @Test func moveToTrashTakesTheContextMenuGroupOfTheCaller() {
    var withInvocation = CommandRegistry()
    TrashCommands.registerMoveToTrash(
      noun: nil, at: ListBed.listPath, into: &withInvocation, contextMenuGroup: 9, isAvailable: { _ in true },
      firstResponder: { nil }, perform: { _ in })
    var withNone = CommandRegistry()
    TrashCommands.registerMoveToTrash(
      noun: nil, at: ListBed.listPath, into: &withNone, contextMenuGroup: 7, isAvailable: { true },
      firstResponder: { nil }, perform: {})

    let id = TrashCommandVerb.moveToTrash.id
    #expect(withInvocation.definition(for: id, at: ListBed.listPath)?.contextMenu?.group == 9)
    #expect(withNone.definition(for: id, at: ListBed.listPath)?.contextMenu?.group == 7)
  }

  /// A production change that fails this test: a caller that gives no group
  /// gets a group other than 0, so its menus move.
  @Test func moveToTrashHasGroupZeroByDefault() {
    let bed = ListBed()

    let definition = bed.registry.definition(for: TrashCommandVerb.moveToTrash.id, at: ListBed.listPath)
    #expect(definition?.contextMenu?.group == 0)
  }

  /// A production change that fails this test: the form with the invocation
  /// has a default group other than the shared default.
  @Test func theInvocationFormHasTheSharedDefaultGroup() {
    var registry = CommandRegistry()
    TrashCommands.registerMoveToTrash(
      noun: nil, at: ListBed.listPath, into: &registry, isAvailable: { _ in true }, firstResponder: { nil },
      perform: { _ in })

    let definition = registry.definition(for: TrashCommandVerb.moveToTrash.id, at: ListBed.listPath)
    #expect(definition?.contextMenu?.group == TrashCommandVerb.defaultContextMenuGroup)
  }

  /// A production change that fails this test: Show Trash shows in a context
  /// menu.
  @Test func showTrashHasNoContextMenu() {
    let bed = ListBed()

    #expect(bed.registry.definition(for: TrashCommandVerb.showTrash.id, at: ListBed.listPath)?.contextMenu == nil)
  }

  // MARK: - A process with no application

  /// A production change that fails this test: a default first responder
  /// reads `NSApp` with no check, and a process with no `NSApplication`
  /// stops at a nil value. The test covers both forms of Move to Trash and
  /// the default of a `TrashCommandTarget`.
  ///
  /// `swift test` runs every test target in one process, and an earlier
  /// test can make the shared application. Then no read can stop the
  /// process, so the test is skipped with its reason and is not counted as
  /// a pass that proves nothing.
  @Test(.enabled("an NSApplication exists in this test process") { await MainActor.run { NSApp == nil } })
  func theDefaultFirstResponderWorksWithNoApplication() {
    var registry = CommandRegistry()
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.listPath)
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.rowPath)
    var runs = 0
    TrashCommands.registerMoveToTrash(noun: nil, at: ListBed.listPath, into: &registry, isAvailable: { true }) {
      runs += 1
    }
    #expect(registry.perform(TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath))
    TrashCommands.registerMoveToTrash(
      noun: nil, at: ListBed.listPath, into: &registry, isAvailable: { _ in true }, perform: { _ in runs += 1 })
    #expect(registry.perform(TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath))
    #expect(runs == 2)

    let selection = SelectionBox(["new"])
    let target = TrashCommandTarget(
      items: TrashBed.items, selection: selection.binding,
      actions: TrashListActions(putBack: { _ in }, emptyTrash: {}, deleteImmediately: { _ in }, onError: { _ in }))
    var trash = CommandRegistry()
    for path in [TrashBed.callerPath, TrashBed.listPath, TrashBed.rowPath("new")] {
      trash.tree = trash.tree.merging(nil, by: .scope, at: path)
    }
    target.register(at: TrashBed.callerPath, into: &trash)
    #expect(trash.availability(of: TrashCommandVerb.putBack.id, at: TrashBed.rowPath("new")).isAvailable)
  }

  // MARK: - The availability of the caller

  /// A production change that fails this test: Show Trash is always
  /// available, or loses the reason of the caller.
  @Test func showTrashTakesTheAvailabilityOfTheCaller() {
    var registry = CommandRegistry()
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.listPath)
    var shows = 0
    TrashCommands.registerShowTrash(
      at: ListBed.listPath, into: &registry, availability: { _ in .unavailable(reason: "The host gives no actions.") }
    ) { shows += 1 }

    let availability = registry.availability(of: TrashCommandVerb.showTrash.id, at: ListBed.listPath)
    #expect(availability == .unavailable(reason: "The host gives no actions."))
    #expect(!registry.perform(TrashCommandVerb.showTrash.id, at: ListBed.listPath))
    #expect(shows == 0)
  }

  /// A production change that fails this test: the form with the
  /// availability of the caller gives the reason "No item is selected." in
  /// place of the reason of the caller.
  @Test func moveToTrashTakesTheReasonOfTheCaller() {
    var registry = CommandRegistry()
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.listPath)
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.rowPath)
    TrashCommands.registerMoveToTrash(
      noun: nil, at: ListBed.listPath, into: &registry,
      availability: { _ in .unavailable(reason: "The board is read only.") }, firstResponder: { nil },
      perform: { _ in })

    let availability = registry.availability(of: TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath)
    #expect(availability == .unavailable(reason: "The board is read only."))
  }

  /// A production change that fails this test: the availability of the
  /// caller wins over the rule of a text input, so Delete in a text field
  /// moves items to the Trash.
  @Test func theTextInputRuleComesBeforeTheAvailabilityOfTheCaller() {
    var registry = CommandRegistry()
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.listPath)
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.rowPath)
    let field = TrashBed.editingTextView()
    TrashCommands.registerMoveToTrash(
      noun: nil, at: ListBed.listPath, into: &registry, availability: { _ in .available }, firstResponder: { field },
      perform: { _ in })

    // The caller says available, so only the rule of a text input can make it unavailable.
    #expect(!registry.availability(of: TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath).isAvailable)

    // A caller that says unavailable does not hide the rule of a text input: the rule comes first.
    var unavailable = CommandRegistry()
    unavailable.tree = unavailable.tree.merging(nil, by: .scope, at: ListBed.listPath)
    unavailable.tree = unavailable.tree.merging(nil, by: .scope, at: ListBed.rowPath)
    TrashCommands.registerMoveToTrash(
      noun: nil, at: ListBed.listPath, into: &unavailable, availability: { _ in .unavailable(reason: "X") },
      firstResponder: { field }, perform: { _ in })
    let availability = unavailable.availability(of: TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath)
    #expect(!availability.isAvailable)
    #expect(availability != .unavailable(reason: "X"))
  }

  /// A production change that fails this test: the availability of the
  /// caller comes before the rule of a Trash, so a row of a Trash shows the
  /// reason of the caller.
  @Test func theTrashRuleComesBeforeTheAvailabilityOfTheCaller() {
    var registry = CommandRegistry()
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.listPath)
    let trashRow = TrashListScope.rowPath(for: "t9", under: ListBed.listPath)
    registry.tree = registry.tree.merging(nil, by: .scope, at: trashRow)
    TrashCommands.registerMoveToTrash(
      noun: nil, at: ListBed.listPath, into: &registry, availability: { _ in .unavailable(reason: "X") },
      firstResponder: { nil }, perform: { _ in })

    let availability = registry.availability(of: TrashCommandVerb.moveToTrash.id, at: trashRow)
    #expect(availability == .unavailable(reason: "The focus is in the Trash."))
  }

  /// A production change that fails this test: a form with `isAvailable:`
  /// gives a reason other than "No item is selected." when the caller says
  /// false.
  @Test func theIsAvailableFormsGiveTheReasonOfNoSelection() {
    let expected = Availability.unavailable(reason: "No item is selected.")
    let bed = ListBed(hasSelection: false)
    #expect(bed.registry.availability(of: TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath) == expected)

    var registry = CommandRegistry()
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.listPath)
    registry.tree = registry.tree.merging(nil, by: .scope, at: ListBed.rowPath)
    TrashCommands.registerMoveToTrash(
      noun: nil, at: ListBed.listPath, into: &registry, isAvailable: { _ in false }, firstResponder: { nil },
      perform: { _ in })
    #expect(registry.availability(of: TrashCommandVerb.moveToTrash.id, at: ListBed.rowPath) == expected)
  }
}
