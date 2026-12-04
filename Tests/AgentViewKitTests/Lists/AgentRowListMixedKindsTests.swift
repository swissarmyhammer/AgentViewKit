import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import SwiftUI
import Testing

@testable import AgentViewKit

/// One row of the mixed list of the tests: a server, a tool of a server, or
/// the row that adds a server. Each kind has its own segment kind.
private nonisolated enum MixedRow: Hashable {
  /// The row of the server with this id.
  case server(String)

  /// The row of the tool with this id.
  case tool(String)

  /// The row that adds a server.
  case newServer

  /// The segment kind of a server row.
  static let serverKind = "server"

  /// The segment kind of a tool row.
  static let toolKind = "tool"

  /// The segment kind of the row that adds a server.
  static let newServerKind = "newServer"

  /// The id of the row that adds a server.
  static let newServerID = "new"

  /// The rows of the section of the server and its tools.
  static let serverSectionRows: [MixedRow] = [.server("a"), .tool("a.read"), .tool("a.write")]

  /// The rows of the section of the row that adds a server.
  static let newSectionRows: [MixedRow] = [.newServer]

  /// The rows of the mixed list, in list order.
  static let listOrder = serverSectionRows + newSectionRows

  /// The focus segment of the row, which the host gives to the list.
  var segment: FocusSegment {
    switch self {
    case .server(let id): FocusSegment(kind: Self.serverKind, id: id)
    case .tool(let id): FocusSegment(kind: Self.toolKind, id: id)
    case .newServer: FocusSegment(kind: Self.newServerKind, id: Self.newServerID)
    }
  }

  /// The text of the row.
  var title: String {
    switch self {
    case .server(let id): "Server \(id)"
    case .tool(let id): "Tool \(id)"
    case .newServer: "New Server"
    }
  }
}

/// The items of the opens of a list, in order.
@MainActor private final class OpenLog {
  /// The item of each open, in order.
  private(set) var items: [MixedRow] = []

  /// Records the open of `item`.
  ///
  /// - Parameter item: The opened item.
  func record(_ item: MixedRow) {
    items.append(item)
  }
}

/// The mixed list of the tests: a section of a server with its tools, and a
/// section with the row that adds a server.
@MainActor private enum MixedBed {
  /// The segment of the list.
  static let listSegment = FocusSegment(kind: "mixedList")

  /// The scope of the list, with no row kind.
  static let scope = AgentRowListScope(list: listSegment)

  /// The path of the scope of the list, with no enclosing scope.
  static let listPath = FocusPath.root(listSegment)

  /// The section of the server and its tools.
  static let servers = AgentRowSection(
    id: "servers", title: "Servers", items: MixedRow.serverSectionRows)

  /// The section of the row that adds a server.
  static let new = AgentRowSection(id: "new", title: "New", items: MixedRow.newSectionRows)

  /// The path of the scope of the row of `item`.
  ///
  /// - Parameter item: The item of a row.
  /// - Returns: The path.
  static func path(of item: MixedRow) -> FocusPath {
    listPath.appending(item.segment)
  }

  /// The list of the two sections.
  ///
  /// - Parameters:
  ///   - current: The segment of the current row, or `nil`.
  ///   - onOpen: The action that opens an item, or `nil`.
  /// - Returns: The list.
  static func list(current: FocusSegment? = nil, onOpen: ((MixedRow) -> Void)? = nil) -> some View {
    AgentRowList(
      sections: [servers, new], segment: \.segment, scope: scope, current: current, onOpen: onOpen
    ) { item in
      Text(verbatim: item.title)
    }
  }
}

/// The commands of a mixed list, registered in a command system with no
/// window, as `AgentRowListKeysTests` registers them.
@MainActor private final class MixedKeysBed {
  /// The command system of the list.
  let system = CommandSystem()

  /// The target of the list.
  let target = AgentRowListTarget()

  /// The segment of each row that the list opened, in order.
  private(set) var opened: [FocusSegment] = []

  /// Registers the open command and the `nav.*` commands of a list of
  /// `rows`.
  ///
  /// - Parameter rows: The rows of the list, in list order.
  init(rows: [MixedRow] = MixedRow.listOrder) {
    target.listPath = MixedBed.listPath
    target.rowSegments = rows.map(\.segment)
    target.open = { [weak self] segment in self?.opened.append(segment) }
    AgentRowListRegistration.register(
      target, nav: NavModeController(system: system, scroller: target), at: MixedBed.listPath,
      into: &system.registry)
  }

  /// Sends `chord` to the list as its key handler does, with the focus on the
  /// row of `item`.
  ///
  /// - Parameters:
  ///   - chord: The chord of the key.
  ///   - item: The item of the focused row.
  /// - Returns: `true` when the list took the key.
  func press(_ chord: KeyChord, on item: MixedRow) -> Bool {
    AgentRowListKeys.perform(
      chord, listPath: MixedBed.listPath, focusedPath: MixedBed.path(of: item), firstResponder: nil,
      in: system)
  }
}

/// An ``AgentRowList`` whose rows have segments of more than one kind
/// (Testudo A5 and B2): one list of servers, tools and a "new" row.
@MainActor @Suite struct AgentRowListMixedKindsTests {
  /// Each pair of rows that stand one after the other, in list order.
  fileprivate nonisolated static let neighbours = Array(zip(MixedRow.listOrder, MixedRow.listOrder.dropFirst()))

  /// A production change that fails this test: the list keeps only the rows
  /// of one segment kind, or drops a header.
  @Test func theListShowsEachRowAndEachHeaderInListOrder() async {
    let expected =
      [AgentRowSectionHeader.identifier(for: MixedBed.servers.id)]
      + MixedBed.servers.items.map { MixedBed.scope.rowIdentifier(for: $0.segment) }
      + [AgentRowSectionHeader.identifier(for: MixedBed.new.id)]
      + MixedBed.new.items.map { MixedBed.scope.rowIdentifier(for: $0.segment) }

    let identifiers = await ControlProbe.host(MixedBed.list()) { hosting in
      accessibilityNodes(of: hosting).flatMap { accessibilitySubtree(of: $0) }
        .compactMap(accessibilityIdentifier(of:)).filter(expected.contains)
    }

    #expect(identifiers == expected)
  }

  /// A production change that fails this test: the identifier of a row
  /// leaves out the kind of its segment.
  @Test func theRowIdentifierHoldsTheListAndTheSegmentOfTheRow() {
    let identifier = MixedBed.scope.rowIdentifier(for: MixedRow.tool("a.read").segment)

    #expect(identifier == "agent-row-mixedList/tool:a.read")
  }

  /// A production change that fails this test: the row element of a mixed
  /// row has an identifier that is not the identifier of its segment.
  @Test func theRowElementHasTheIdentifierOfItsSegment() async {
    let identifier = MixedBed.scope.rowIdentifier(for: MixedRow.tool("a.read").segment)

    let found = await ControlProbe.read(identifier, in: MixedBed.list()) { _ in true }

    #expect(found == true)
  }

  /// A production change that fails this test: the move down goes by the
  /// segments of one kind, so it skips a row of another kind.
  ///
  /// - Parameters:
  ///   - from: The row with the focus.
  ///   - to: The next row in list order.
  @Test(arguments: neighbours)
  fileprivate func theDownArrowMovesToTheNextRowOfAnyKind(from: MixedRow, to: MixedRow) async {
    let bed = MixedKeysBed()

    let reveal = await bed.target.reveal(toward: .down, from: MixedBed.path(of: from))

    #expect(reveal == .target(MixedBed.path(of: to)))
  }

  /// A production change that fails this test: the move up goes by the
  /// segments of one kind, so it skips a row of another kind.
  ///
  /// - Parameters:
  ///   - before: The row before the focused row in list order.
  ///   - from: The row with the focus.
  @Test(arguments: neighbours)
  fileprivate func theUpArrowMovesToTheRowBeforeOfAnyKind(before: MixedRow, from: MixedRow) async {
    let bed = MixedKeysBed()

    let reveal = await bed.target.reveal(toward: .up, from: MixedBed.path(of: from))

    #expect(reveal == .target(MixedBed.path(of: before)))
  }

  /// A production change that fails this test: Return opens a row by its id
  /// alone, so it opens the first row with that id, of the wrong kind.
  @Test func returnOpensTheSegmentOfTheFocusedRowWhenAnotherKindHasItsID() {
    let bed = MixedKeysBed(rows: [.server("a.read"), .tool("a.read")])

    _ = bed.press(KeyChord.return, on: .tool("a.read"))

    #expect(bed.opened == [MixedRow.tool("a.read").segment])
  }

  /// A production change that fails this test: the list does not take Esc
  /// on a row of a mixed list, so the focus does not go out to the list.
  @Test func escapeOnAMixedRowDrillsOutToTheList() {
    let bed = MixedKeysBed()

    #expect(bed.press(KeyChord.escape, on: .tool("a.write")))
  }

  /// A production change that fails this test: Return on a row calls
  /// `onOpen` with the item of another row, or with no item.
  ///
  /// - Parameter item: The item of the focused row.
  @Test(arguments: MixedRow.listOrder)
  fileprivate func returnOnARowOpensTheItemOfThatRow(_ item: MixedRow) async {
    let system = CommandSystem()
    let log = OpenLog()

    let taken = await ControlProbe.host(MixedBed.list(onOpen: log.record).commandSystem(system)) { _ in
      system.registry.performKey(KeyChord.return.asSequence, at: MixedBed.path(of: item))
    }

    #expect(taken && log.items == [item])
  }

  /// A production change that fails this test: `current` marks a row by its
  /// id alone, so a row of another kind with the same id is selected too.
  @Test func theCurrentSegmentMarksItsRow() async {
    let selection = await Self.selection(ofRow: .tool("a.read"), current: MixedRow.tool("a.read").segment)

    #expect(selection == true)
  }

  /// A production change that fails this test: `current` marks a row by its
  /// id alone, so a row of another kind with the same id is selected too.
  @Test func theCurrentSegmentDoesNotMarkARowOfAnotherKindWithTheSameID() async {
    let selection = await Self.selection(ofRow: .server("a.read"), current: MixedRow.tool("a.read").segment)

    #expect(selection == false)
  }

  /// Tells if the row of `item` is selected in a flat list of a server and a
  /// tool with the same id, with `current` as the current row.
  ///
  /// The selectable surface of the row gives the selected trait to the
  /// element of its content, in the row element, so the read looks at each
  /// element of the row.
  ///
  /// - Parameters:
  ///   - item: The item of the row to read.
  ///   - current: The segment of the current row.
  /// - Returns: `true` when an element of the row has the selected trait, or
  ///   `nil` when no single row element has the identifier of the row.
  fileprivate static func selection(ofRow item: MixedRow, current: FocusSegment) async -> Bool? {
    let list = AgentRowList(
      [MixedRow.server("a.read"), .tool("a.read")], segment: \.segment, scope: MixedBed.scope,
      current: current
    ) { item in
      Text(verbatim: item.title)
    }
    let identifier = MixedBed.scope.rowIdentifier(for: item.segment)
    return await ControlProbe.read(identifier, in: list) { row in
      accessibilitySubtree(of: row).contains { accessibilityIsSelected($0) == true }
    }
  }
}
