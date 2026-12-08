import AgentViewKitStyle
import EditorCommands
import SwiftUI
import Testing

/// Checks the clicks on the rows of a Trash: the target writes the new
/// selection to the store of the caller.
@Suite @MainActor struct TrashSelectionTests {
  @Test func theRowsAreNewestFirst() {
    let bed = TrashBed()

    #expect(bed.target.orderedItems.map(\.id) == ["new", "middle", "old"])
  }

  @Test func aClickSelectsOnlyTheRow() {
    let bed = TrashBed(selected: ["old", "middle"])

    bed.target.select("new", modifiers: [])

    #expect(bed.selection.ids == ["new"])
  }

  @Test func aCommandClickAddsTheRow() {
    let bed = TrashBed(selected: ["old"])

    bed.target.select("new", modifiers: .command)

    #expect(bed.selection.ids == ["old", "new"])
  }

  @Test func aCommandClickOnASelectedRowRemovesIt() {
    let bed = TrashBed(selected: ["old", "new"])

    bed.target.select("new", modifiers: .command)

    #expect(bed.selection.ids == ["old"])
  }

  @Test func aShiftClickSelectsTheRowsUpToTheNearestSelectedRow() {
    let bed = TrashBed(selected: ["new"])

    bed.target.select("old", modifiers: .shift)

    #expect(bed.selection.ids == ["new", "middle", "old"])
  }

  @Test func aShiftClickWithNoSelectionSelectsTheRow() {
    let bed = TrashBed()

    bed.target.select("middle", modifiers: .shift)

    #expect(bed.selection.ids == ["middle"])
  }

  @Test func theCommandOfACommandClickAddsTheRowOfItsPath() {
    let bed = TrashBed(selected: ["old"])

    _ = bed.registry.perform(CommandID("trashList.toggleSelection"), at: TrashBed.rowPath("new"))

    #expect(bed.selection.ids == ["old", "new"])
  }

  @Test func theCommandOfAShiftClickAddsTheRange() {
    let bed = TrashBed(selected: ["new"])

    _ = bed.registry.perform(CommandID("trashList.extendSelection"), at: TrashBed.rowPath("old"))

    #expect(bed.selection.ids == ["new", "middle", "old"])
  }
}
