import AgentViewKitStyle
import EditorCommands
import Testing

/// Checks that each command of a Trash calls the closure of the caller with
/// the right ids. Each wait ends at the call of a closure.
@Suite @MainActor struct TrashActionTests {
  @Test func putBackGivesTheSelectedIDsNewestFirst() async {
    let bed = TrashBed(selected: ["old", "new"])

    bed.perform(.putBack)

    #expect(await bed.log.next() == .putBack(["new", "old"]))
  }

  @Test func deleteImmediatelyAsksFirst() {
    let bed = TrashBed(selected: ["old"])

    bed.perform(.deleteImmediately)

    #expect(bed.target.pendingConfirmation?.action == .deleteImmediately(ids: ["old"]))
  }

  @Test func aConfirmedDeleteGivesTheSelectedIDs() async {
    let bed = TrashBed(selected: ["old", "middle"])
    bed.perform(.deleteImmediately)

    bed.target.confirmPending()

    #expect(await bed.log.next() == .deleteImmediately(["middle", "old"]))
  }

  @Test func emptyTrashAsksFirst() {
    let bed = TrashBed()

    bed.perform(.emptyTrash)

    #expect(bed.target.pendingConfirmation?.action == .emptyTrash)
  }

  @Test func aConfirmedEmptyTrashEmptiesTheTrash() async {
    let bed = TrashBed()
    bed.perform(.emptyTrash)

    bed.target.confirmPending()

    #expect(await bed.log.next() == .emptyTrash)
  }

  @Test func theOptionKeyEmptiesTheTrashWithNoAlert() async {
    let bed = TrashBed(optionKey: true)

    bed.perform(.emptyTrash)

    #expect(await bed.log.next() == .emptyTrash)
  }

  @Test func theOptionKeyShowsNoAlert() {
    let bed = TrashBed(optionKey: true)

    bed.perform(.emptyTrash)

    #expect(bed.target.pendingConfirmation == nil)
  }

  @Test func cancelEndsTheAlert() {
    let bed = TrashBed()
    bed.perform(.emptyTrash)

    bed.target.cancelPending()

    #expect(bed.target.pendingConfirmation == nil)
  }

  @Test func cancelCallsNoClosure() async {
    let bed = TrashBed(selected: ["old"])
    bed.perform(.deleteImmediately)

    bed.target.cancelPending()
    bed.target.confirmPending()
    bed.perform(.putBack)

    #expect(await bed.log.next() == .putBack(["old"]))
  }

  @Test(arguments: [TrashCommandVerb.putBack, .deleteImmediately, .emptyTrash])
  func theErrorOfAClosureGoesToTheCaller(verb: TrashCommandVerb) async {
    let bed = TrashBed(selected: ["old"], failure: TrashFixtureError())

    bed.perform(verb)
    bed.target.confirmPending()

    #expect(await bed.log.next() == .error(TrashFixtureError().description))
  }

  @Test func theErrorOfLoadMoreGoesToTheCaller() async {
    let bed = TrashBed(failure: TrashFixtureError())

    await bed.target.loadMore()

    #expect(bed.log.calls == [.error(TrashFixtureError().description)])
  }

  @Test func loadMoreCallsTheCaller() async {
    let bed = TrashBed()

    await bed.target.loadMore()

    #expect(bed.log.calls == [.loadMore])
  }

  @Test func aCancelledClosureIsNoError() async {
    let bed = TrashBed(failure: CancellationError())

    await bed.target.loadMore()

    #expect(bed.log.calls.isEmpty)
  }

  @Test func theKeyOfEmptyTrashAsksFirst() {
    let bed = TrashBed()

    bed.press(TrashCommandVerb.emptyTrash.chords[0])

    #expect(bed.target.pendingConfirmation?.action == .emptyTrash)
  }

  @Test func theOptionKeyOfEmptyTrashEmptiesTheTrash() async {
    let bed = TrashBed(optionKey: true)

    bed.press(TrashCommandVerb.emptyTrash.chords[1])

    #expect(await bed.log.next() == .emptyTrash)
  }

  @Test func theKeyOfDeleteImmediatelyAsksFirst() {
    let bed = TrashBed(selected: ["new"])

    bed.press(TrashCommandVerb.deleteImmediately.chords[0])

    #expect(bed.target.pendingConfirmation?.action == .deleteImmediately(ids: ["new"]))
  }
}
