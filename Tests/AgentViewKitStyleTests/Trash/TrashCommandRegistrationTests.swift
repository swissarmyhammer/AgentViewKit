import AgentViewKitStyle
import EditorCommands
import Testing

/// Checks where the Trash registers its commands: at the path of the scope of
/// the caller, so the deepest scope wins.
@Suite @MainActor struct TrashCommandRegistrationTests {
  /// The verbs that the view of a Trash registers.
  nonisolated static let listVerbs: [TrashCommandVerb] = [.putBack, .emptyTrash, .deleteImmediately]

  @Test(arguments: listVerbs) func theTargetRegistersEachVerbAtThePathOfTheCaller(verb: TrashCommandVerb) {
    let bed = TrashBed()

    #expect(bed.registry.definition(for: verb.id, at: TrashBed.callerPath) != nil)
  }

  /// A production change that fails this test: a command of the Trash list
  /// leaves the shared default context menu group, or Empty Trash shows in a
  /// context menu.
  @Test func theTargetKeepsTheDefaultContextMenuGroup() {
    let bed = TrashBed()

    for verb in [TrashCommandVerb.putBack, .deleteImmediately] {
      let definition = bed.registry.definition(for: verb.id, at: TrashBed.callerPath)
      #expect(definition?.contextMenu?.group == TrashCommandVerb.defaultContextMenuGroup, "\(verb)")
    }
    #expect(bed.registry.definition(for: TrashCommandVerb.emptyTrash.id, at: TrashBed.callerPath)?.contextMenu == nil)
  }

  @Test func theTargetDoesNotRegisterMoveToTrash() {
    let bed = TrashBed()

    #expect(bed.registry.definition(for: TrashCommandVerb.moveToTrash.id, at: TrashBed.callerPath) == nil)
  }

  @Test(arguments: listVerbs) func unregisterRemovesEachVerb(verb: TrashCommandVerb) {
    var bed = TrashBed()

    TrashCommandTarget<TrashFixtureItem>.unregister(at: TrashBed.callerPath, from: &bed.registry)

    #expect(bed.registry.definition(for: verb.id, at: TrashBed.callerPath) == nil)
  }

  @Test func theKeyOfPutBackAtARowPutsBackTheSelection() async {
    let bed = TrashBed(selected: ["old"])

    bed.press(TrashCommandVerb.putBack.chords[0])

    #expect(await bed.log.next() == .putBack(["old"]))
  }

  @Test func eachVerbHasItsSharedID() {
    let ids = TrashCommandVerb.allCases.map(\.id.rawValue)

    #expect(
      ids == ["trash.moveToTrash", "trash.putBack", "trash.emptyTrash", "trash.deleteImmediately", "trash.show"])
  }
}
