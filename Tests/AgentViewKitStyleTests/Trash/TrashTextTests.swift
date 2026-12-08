import AgentViewKitStyle
import Foundation
import Testing

/// Checks the titles of the trash commands, the text of the alerts and the
/// removal line of a row.
@Suite @MainActor struct TrashTextTests {
  @Test func moveToTrashNamesTheNounOfTheCaller() {
    #expect(TrashCommandVerb.moveToTrash.title(noun: "MCP Server") == "Move MCP Server to Trash")
  }

  @Test func moveToTrashWithNoNounIsTheFinderTitle() {
    #expect(TrashCommandVerb.moveToTrash.title(noun: nil) == "Move to Trash")
  }

  @Test func theShortTitleOfMoveToTrashHasNoNoun() {
    #expect(TrashCommandVerb.moveToTrash.buttonTitle == "Move to Trash")
  }

  @Test func theVerbsOfTheTrashHaveTheFinderTitles() {
    let titles = [TrashCommandVerb.putBack, .emptyTrash, .deleteImmediately, .showTrash].map { $0.title(noun: "Task") }

    #expect(titles == ["Put Back", "Empty Trash…", "Delete Immediately…", "Show Trash"])
  }

  @Test func theDeleteAlertOfOneItemNamesTheItem() {
    let confirmation = TrashConfirmation.deleteImmediately([TrashBed.items[0]])

    #expect(confirmation.title == "Are you sure you want to delete “Old Task”?")
  }

  @Test func theDeleteAlertOfOneItemSaysThisItem() {
    let confirmation = TrashConfirmation.deleteImmediately([TrashBed.items[0]])

    #expect(confirmation.message == "This item will be deleted immediately. You can’t undo this action.")
  }

  @Test func theDeleteAlertOfManyItemsCountsTheItems() {
    let confirmation = TrashConfirmation.deleteImmediately(TrashBed.items)

    #expect(confirmation.title == "Are you sure you want to delete the 3 selected items?")
  }

  @Test func theDeleteMessageOfManyItemsCountsTheItems() {
    let confirmation = TrashConfirmation.deleteImmediately(TrashBed.items)

    #expect(confirmation.message == "3 items will be deleted immediately. You can’t undo this action.")
  }

  @Test func theDeleteAlertDeletesTheItemsOfItsAction() {
    let confirmation = TrashConfirmation.deleteImmediately(TrashBed.items)

    #expect(confirmation.action == .deleteImmediately(ids: ["old", "middle", "new"]))
  }

  @Test func theDeleteButtonIsDelete() {
    #expect(TrashConfirmation.deleteImmediately(TrashBed.items).confirmTitle == "Delete")
  }

  @Test func theEmptyTrashAlertHasTheFinderText() {
    let confirmation = TrashConfirmation.emptyTrash

    #expect(
      [confirmation.title, confirmation.message, confirmation.confirmTitle] == [
        "Are you sure you want to permanently erase the items in the Trash?", "You can’t undo this action.",
        "Empty Trash",
      ])
  }

  @Test func theCancelButtonIsCancel() {
    #expect(TrashConfirmation.cancelTitle == "Cancel")
  }

  /// One day, in seconds.
  static let day: TimeInterval = 86_400

  @Test func theRemovalLineOfYesterdayNamesTheDayAndWhoRemovedTheItem() {
    let line = TrashRemovalText.line(
      removedAt: TrashBed.now, removedBy: "Alice", relativeTo: TrashBed.now + Self.day)

    #expect(line == "Moved to Trash yesterday by Alice")
  }

  @Test func theRemovalLineWithNoActorNamesTheDayOnly() {
    let line = TrashRemovalText.line(removedAt: TrashBed.now, removedBy: nil, relativeTo: TrashBed.now + Self.day)

    #expect(line == "Moved to Trash yesterday")
  }

  @Test func theTooltipOfTheRemovalLineIsTheDateRemoved() {
    let text = TrashRemovalText.dateRemoved(TrashBed.now)

    #expect(text == "Date Removed: \(TrashBed.now.formatted(date: .abbreviated, time: .shortened))")
  }

  @Test func theRemovalLineStartsWithMovedToTrash() {
    let line = TrashRemovalText.line(removedAt: TrashBed.now, removedBy: nil, relativeTo: TrashBed.now)

    #expect(line.hasPrefix("Moved to Trash "))
  }

  @Test func theRemovalLineWithNoActorNamesNobody() {
    let line = TrashRemovalText.line(removedAt: TrashBed.now, removedBy: nil, relativeTo: TrashBed.now)

    #expect(!line.contains(" by "))
  }
}
