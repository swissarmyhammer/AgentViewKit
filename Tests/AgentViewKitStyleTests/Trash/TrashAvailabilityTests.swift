import AgentViewKitStyle
import EditorCommands
import Testing

/// Checks when each command of a Trash can run.
@Suite @MainActor struct TrashAvailabilityTests {
  /// The verbs that act on the selection.
  nonisolated static let selectionVerbs: [TrashCommandVerb] = [.putBack, .deleteImmediately]

  /// The verbs that the view of a Trash registers.
  nonisolated static let listVerbs: [TrashCommandVerb] = [.putBack, .emptyTrash, .deleteImmediately]

  @Test(arguments: selectionVerbs) func aVerbOfTheSelectionNeedsASelection(verb: TrashCommandVerb) {
    let bed = TrashBed()

    #expect(!bed.availability(of: verb).isAvailable)
  }

  @Test(arguments: selectionVerbs) func aVerbOfTheSelectionRunsWithASelection(verb: TrashCommandVerb) {
    let bed = TrashBed(selected: ["middle"])

    #expect(bed.availability(of: verb).isAvailable)
  }

  @Test func aSelectionOfNoItemOfTheListIsNoSelection() {
    let bed = TrashBed(selected: ["gone"])

    #expect(!bed.availability(of: .putBack).isAvailable)
  }

  @Test func emptyTrashNeedsAnItem() {
    let bed = TrashBed(items: [])

    #expect(!bed.registry.availability(of: TrashCommandVerb.emptyTrash.id, at: TrashBed.callerPath).isAvailable)
  }

  @Test func emptyTrashRunsWithItemsAndNoSelection() {
    let bed = TrashBed()

    #expect(bed.availability(of: .emptyTrash).isAvailable)
  }

  @Test(arguments: listVerbs) func noVerbRunsInATextInput(verb: TrashCommandVerb) {
    let bed = TrashBed(selected: ["new"], responder: TrashBed.editingTextView())

    #expect(!bed.availability(of: verb).isAvailable)
  }

  @Test func theKeyOfPutBackGoesOnInATextInput() {
    let bed = TrashBed(selected: ["new"], responder: TrashBed.editingTextView())

    #expect(!bed.press(TrashCommandVerb.putBack.chords[0]))
  }
}
