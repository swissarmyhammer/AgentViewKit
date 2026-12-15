import EditorCommands
import EditorCommandsUI
import Testing

@testable import AgentViewKit

/// The commands of one ``AgentRowList`` of two rows that open, registered in a
/// command system with no window.
@MainActor private final class KeysBed {
  /// The ids of the rows, in list order.
  static let ids = ["first", "second"]

  /// The path of the scope of the list.
  static let listPath = FocusPath.root(FocusSegment(kind: "keysList"))

  /// The segment kind of each row.
  static let rowKind = "keysRow"

  /// The path of the second row, which has the focus in each test.
  static let rowPath = listPath.appending(FocusSegment(kind: rowKind, id: ids[1]))

  /// The command system of the list.
  let system = CommandSystem()

  /// The target of the list.
  let target = AgentRowListTarget()

  /// The id of each row that the list opened, in order.
  private(set) var opened: [String] = []

  /// Registers the open command and the `nav.*` commands of the list.
  ///
  /// - Parameter opensOnClick: Whether a click opens a row of the list.
  init(opensOnClick: Bool = false) {
    target.opensOnClick = opensOnClick
    target.listPath = Self.listPath
    target.rowSegments = Self.ids.map { FocusSegment(kind: Self.rowKind, id: $0) }
    target.open = { [weak self] segment in self?.opened.append(segment.id ?? "") }
    AgentRowListRegistration.register(
      target, nav: NavModeController(system: system, scroller: target), at: Self.listPath,
      into: &system.registry)
  }

  /// Sends `chord` to the registry at the second row, as the key router of
  /// the window (`.commandKeyRouting()`) does with the focus on that row.
  ///
  /// - Parameter chord: The chord of the key.
  /// - Returns: `true` when the registry took the key.
  func route(_ chord: KeyChord) -> Bool {
    system.registry.performKey(chord.asSequence, at: Self.rowPath)
  }
}

/// The keys of an ``AgentRowList`` in its registry, as the key router of the
/// window performs them at the focused row. The rule of the router for a
/// field in edit is a rule of EditorKit; the hosted tests of the rename field
/// check it in a window.
@MainActor struct AgentRowListKeysTests {
  @Test func returnOpensTheRow() {
    let bed = KeysBed()

    _ = bed.route(KeyChord.return)

    #expect(bed.opened == [KeysBed.ids[1]])
  }

  @Test func escapeDrillsOut() {
    let bed = KeysBed()

    #expect(bed.route(KeyChord.escape))
  }

  /// A production change that fails this test: the second click of a double
  /// click opens a row of a list that opens on a click, which the first click
  /// opened already.
  @Test func aDoubleClickOpensNothingInAListThatOpensOnAClick() {
    let bed = KeysBed(opensOnClick: true)

    #expect(bed.route(StandardChords.openClick))
    #expect(bed.opened.isEmpty)
  }

  // MARK: - Standard Mac keys

  /// A production change that fails this test: the keymap does not bind the
  /// double click (`StandardChords.openClick`) to the open command, so the
  /// `.commandClick` of a row of an `openOn: .doubleClick` list runs nothing.
  @Test func aDoubleClickOpensTheRow() {
    let bed = KeysBed()

    _ = bed.route(StandardChords.openClick)

    #expect(bed.opened == [KeysBed.ids[1]])
  }

  /// A production change that fails this test: Space does not open the
  /// selected row through the keymap (card ^rzf0y6k).
  @Test func spaceOpensTheRow() {
    let bed = KeysBed()

    _ = bed.route(KeyChord.space)

    #expect(bed.opened == [KeysBed.ids[1]])
  }

  /// A production change that fails this test: Space opens the row while a
  /// field in a row of the list is in edit, so the field gets no space.
  @Test func spaceWithAFieldInEditInTheListDoesNotOpenTheRow() {
    let bed = KeysBed()
    bed.target.textInputPath = { KeysBed.rowPath }

    _ = bed.route(KeyChord.space)

    #expect(bed.opened.isEmpty)
  }

  /// A production change that fails this test: Command-O does not open the
  /// selected row (decision of the user, 2026-12-07).
  @Test func commandOOpensTheRow() {
    let bed = KeysBed()

    _ = bed.route(AgentKeymap.open)

    #expect(bed.opened == [KeysBed.ids[1]])
  }

  /// A production change that fails this test: Command-Down Arrow does not
  /// open the selected row, as it opens the selected item in the Finder.
  @Test func commandDownArrowOpensTheRow() {
    let bed = KeysBed()

    _ = bed.route(StandardChords.open)

    #expect(bed.opened == [KeysBed.ids[1]])
  }

  /// A production change that fails this test: Command-O opens the row
  /// while a field in a row of the list is in edit.
  @Test func commandOWithAFieldInEditInTheListDoesNotOpenTheRow() {
    let bed = KeysBed()
    bed.target.textInputPath = { KeysBed.rowPath }

    _ = bed.route(AgentKeymap.open)

    #expect(bed.opened.isEmpty)
  }

  /// A production change that fails this test: Command-Down Arrow opens the
  /// row while a field in a row of the list is in edit, so the caret of the
  /// field does not go to the end.
  @Test func commandDownArrowWithAFieldInEditInTheListDoesNotOpenTheRow() {
    let bed = KeysBed()
    bed.target.textInputPath = { KeysBed.rowPath }

    _ = bed.route(StandardChords.open)

    #expect(bed.opened.isEmpty)
  }

  /// A production change that fails this test: a field in edit outside the
  /// list stops Command-O on a row of the list.
  @Test func commandOWithAFieldInEditOutsideTheListOpensTheRow() {
    let bed = KeysBed()
    bed.target.textInputPath = { FocusPath.root(FocusSegment(kind: "hostSearch")) }

    _ = bed.route(AgentKeymap.open)

    #expect(bed.opened == [KeysBed.ids[1]])
  }
}
