import AgentViewKitDemoSupport
import AgentViewKitTestSupport
import EditorCommands
import EditorTrash
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The Trash of the session list (user decision, 2026-12-08): Move to Trash
/// in the session list, and Put Back, Empty Trash and Delete Immediately in
/// the Trash view, each through the connection model.
///
/// Each test opens a ``ScriptedSession`` whose agent serves the session
/// Trash, and runs the commands in a registry that the test holds. The
/// agent answers the `session/list` requests in the order of the model: the
/// session list first, then the Trash list.
@Suite(.serialized) @MainActor struct SessionTrashTests {
  /// The id of the session that a test moves to the Trash or puts back.
  static let movedID = "s2"

  /// The id of a second trashed session.
  static let olderID = "s3"

  /// The title of the moved session.
  static let movedTitle = "Draft"

  /// The title that the agent gives the moved session on Put Back, when a
  /// live session has its name.
  static let renamedTitle = "Draft 2"

  /// The live session that the scripted agent opened.
  static let openSession = SessionTrashFixtures.session(ScriptedSession.sessionID, title: "Open")

  /// The session list with the open session and the moved session.
  static let fullList = SessionTrashFixtures.page([
    openSession, SessionTrashFixtures.session(movedID, title: movedTitle),
  ])

  /// The session list with the open session only.
  static let openOnlyList = SessionTrashFixtures.page([openSession])

  /// The Trash with the two trashed sessions, the older one first.
  static let trash = SessionTrashFixtures.page([
    SessionTrashFixtures.trashedSession(olderID, title: "Old", trashedAt: "2026-12-01T10:00:00Z"),
    SessionTrashFixtures.trashedSession(movedID, title: movedTitle, trashedAt: "2026-12-08T10:00:00Z"),
  ])

  /// The empty Trash.
  static let emptyTrash = SessionTrashFixtures.page([])

  /// Opens a session on an agent that serves the session Trash, with the
  /// `session/list` results in the order that the test needs.
  ///
  /// - Parameters:
  ///   - lists: The `session/list` results, in order.
  ///   - failing: The methods that get an error.
  /// - Returns: The scripted session.
  static func open(lists: [String], failing: Set<String> = []) async throws -> ScriptedSession {
    try await ScriptedSession.open { agent in
      agent.results["initialize"] = SessionTrashFixtures.initializeResult
      agent.resultQueues["session/list"] = lists
      agent.failingMethods = failing
    }
  }

  // MARK: - Move to Trash

  @Test func theSessionListRegistersMoveToTrashAtItsScopeWithTheNoun() async throws {
    let session = try await Self.open(lists: [Self.fullList])
    defer { session.close() }
    let bed = SessionListTrashBed(connection: session.connection)

    let row = bed.registry.row(of: TrashCommandVerb.moveToTrash.id, at: bed.rowPath(Self.movedID))

    #expect(bed.registry.definition(for: TrashCommandVerb.moveToTrash.id, at: bed.scopePath) != nil)
    #expect(row?.title == "Move to Trash")
    #expect(row?.paletteTitle == "Move Session to Trash")
  }

  @Test(arguments: TrashCommandVerb.moveToTrash.chords)
  func eachKeyOfMoveToTrashOnARowCallsTheTrashOfTheModel(chord: KeyChord) async throws {
    let session = try await Self.open(lists: [Self.fullList, Self.openOnlyList])
    defer { session.close() }
    try await session.connection.refreshSessions()
    let bed = SessionListTrashBed(connection: session.connection)

    #expect(bed.registry.performKey(chord.asSequence, at: bed.rowPath(Self.movedID)))
    try await bed.runStartedCalls()

    let trash = try #require(session.agent.messages(method: "_sah/session/trash").first)
    #expect(trash["params"]?["sessionId"] == .string(Self.movedID))
    #expect(bed.startedIDs == [SessionId(rawValue: Self.movedID)])
    #expect(session.connection.sessions.map(\.sessionId.rawValue) == [ScriptedSession.sessionID])
  }

  @Test func theListTellsTheHostTheIDOfTheMovedSessionAfterTheMove() async throws {
    let session = try await Self.open(lists: [Self.fullList, Self.openOnlyList])
    defer { session.close() }
    try await session.connection.refreshSessions()
    let bed = SessionListTrashBed(connection: session.connection)

    bed.registry.performKey(TrashCommandVerb.moveToTrash.chords[0].asSequence, at: bed.rowPath(Self.movedID))
    #expect(bed.movedIDs.isEmpty)
    try await bed.runStartedCalls()

    #expect(bed.movedIDs == [SessionId(rawValue: Self.movedID)])
  }

  @Test func aFailedMoveDoesNotTellTheHost() async throws {
    let session = try await Self.open(lists: [Self.fullList], failing: ["_sah/session/trash"])
    defer { session.close() }
    try await session.connection.refreshSessions()
    let bed = SessionListTrashBed(connection: session.connection)

    bed.registry.performKey(TrashCommandVerb.moveToTrash.chords[0].asSequence, at: bed.rowPath(Self.movedID))
    await #expect(throws: (any Error).self) { try await bed.runStartedCalls() }

    #expect(bed.movedIDs.isEmpty)
    #expect(session.connection.sessions.map(\.sessionId.rawValue).contains(Self.movedID))
  }

  /// While a text input edits, such as the search field of the list, Delete
  /// and Command-Delete keep their text meaning: the key router of the window
  /// gives each key of Move to Trash to the text input first
  /// (`CommandDefinition.keysYieldToTextInput`).
  @Test(arguments: TrashCommandVerb.moveToTrash.chords)
  func eachKeyOfMoveToTrashYieldsToATextInput(chord: KeyChord) async throws {
    let session = try await Self.open(lists: [Self.fullList])
    defer { session.close() }
    try await session.connection.refreshSessions()
    let bed = SessionListTrashBed(connection: session.connection)

    #expect(bed.registry.keyYieldsToTextInput(chord.asSequence, at: bed.rowPath(Self.movedID)))
  }

  @Test func moveToTrashIsUnavailableOffASessionRow() async throws {
    let session = try await Self.open(lists: [])
    defer { session.close() }
    let bed = SessionListTrashBed(connection: session.connection)

    #expect(!bed.registry.availability(of: TrashCommandVerb.moveToTrash.id, at: bed.listPath).isAvailable)
  }

  @Test func withNoTrashTheListRegistersNoTrashCommand() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let bed = SessionListTrashBed(connection: session.connection, showsTrash: true)

    #expect(!session.connection.canTrashSessions)
    #expect(bed.registry.definition(for: TrashCommandVerb.moveToTrash.id, at: bed.scopePath) == nil)
    #expect(bed.registry.definition(for: TrashCommandVerb.showTrash.id, at: bed.scopePath) == nil)
  }

  @Test func showTrashRegistersOnlyWithTheActionOfTheHost() async throws {
    let session = try await Self.open(lists: [])
    defer { session.close() }
    let withNoAction = SessionListTrashBed(connection: session.connection)
    let withAction = SessionListTrashBed(connection: session.connection, showsTrash: true)

    let showTrash = TrashCommandVerb.showTrash.id
    #expect(withNoAction.registry.definition(for: showTrash, at: withNoAction.scopePath) == nil)
    #expect(withAction.registry.perform(showTrash, at: withAction.rowPath(Self.movedID)))
    #expect(withAction.shows == 1)
  }

  // MARK: - The Trash view

  @Test func theTrashViewListsTheTrashedSessionsNewestFirst() async throws {
    let session = try await Self.open(lists: [Self.trash])
    defer { session.close() }
    try await session.connection.refreshTrashedSessions()

    let target = TrashCommandTarget(
      items: SessionTrashView.items(of: session.connection), selection: .constant([]),
      actions: SessionTrashView.actions(for: session.connection) { _ in })

    #expect(target.orderedItems.map(\.id) == [Self.movedID, Self.olderID])
    #expect(target.orderedItems.map(\.title) == [Self.movedTitle, "Old"])
    #expect(target.orderedItems.first?.folder == ScriptedSession.workingDirectory)
    // A path is never text: the item has no detail line with the folder.
    #expect(target.orderedItems.allSatisfy { $0.detail.isEmpty })
  }

  /// The Back of the Trash list calls the `onBack` of the view. With no
  /// `onBack`, the Trash list has no Back.
  @Test func theBackOfTheTrashListCallsOnBack() async throws {
    let session = try await Self.open(lists: [])
    defer { session.close() }
    var backs = 0

    let actions = SessionTrashView.actions(for: session.connection, onBack: { backs += 1 }) { _ in }
    actions.back?()

    #expect(backs == 1)
    #expect(SessionTrashView.actions(for: session.connection) { _ in }.back == nil)
  }

  /// The agent renames a session on Put Back when a live session has its
  /// name. The model loads the session list again after the Put Back, so the
  /// list has the new name when the session shows again.
  @Test func putBackWithARenameShowsTheNewNameInTheSessionList() async throws {
    let renamedList = SessionTrashFixtures.page([
      Self.openSession, SessionTrashFixtures.session(Self.movedID, title: Self.renamedTitle),
    ])
    let session = try await Self.open(lists: [Self.openOnlyList, Self.trash, renamedList, Self.emptyTrash])
    defer { session.close() }
    try await session.connection.refreshSessions()
    try await session.connection.refreshTrashedSessions()

    try await SessionTrashView.actions(for: session.connection) { _ in }.putBack([Self.movedID])

    let putBack = try #require(session.agent.messages(method: "_sah/session/putBack").first)
    #expect(putBack["params"]?["sessionId"] == .string(Self.movedID))
    let rows = SessionListView.sessions(in: session.connection.sessions, matching: "")
    #expect(rows.map(SessionListView.title(of:)) == ["Open", Self.renamedTitle])
    #expect(session.connection.trashedSessions.isEmpty)
  }

  @Test func emptyTrashSendsEmptyTrashWithNoIDs() async throws {
    let session = try await Self.open(lists: [Self.trash, Self.emptyTrash])
    defer { session.close() }
    try await session.connection.refreshTrashedSessions()

    try await SessionTrashView.actions(for: session.connection) { _ in }.emptyTrash()

    let empty = try #require(session.agent.messages(method: "_sah/session/emptyTrash").first)
    #expect(empty["params"]?["sessionIds"] == nil)
    #expect(session.connection.trashedSessions.isEmpty)
  }

  @Test func deleteImmediatelySendsEmptyTrashWithTheIDs() async throws {
    let remaining = SessionTrashFixtures.page([
      SessionTrashFixtures.trashedSession(Self.olderID, title: "Old", trashedAt: "2026-12-01T10:00:00Z")
    ])
    let session = try await Self.open(lists: [Self.trash, remaining])
    defer { session.close() }
    try await session.connection.refreshTrashedSessions()

    try await SessionTrashView.actions(for: session.connection) { _ in }.deleteImmediately([Self.movedID])

    let empty = try #require(session.agent.messages(method: "_sah/session/emptyTrash").first)
    #expect(empty["params"]?["sessionIds"] == .array([.string(Self.movedID)]))
    #expect(session.connection.trashedSessions.map(\.id.rawValue) == [Self.olderID])
  }

  /// A failed Put Back goes to the `onError` of the Trash list, and the
  /// session stays in the Trash.
  @Test func aFailedPutBackShowsThroughOnError() async throws {
    let session = try await Self.open(lists: [Self.trash], failing: ["_sah/session/putBack"])
    defer { session.close() }
    try await session.connection.refreshTrashedSessions()
    let errors = ErrorWait()
    var registry = CommandRegistry()
    let path = FocusPath.root(SessionTrashView.segment(for: session.connection))
    let rowPath = TrashListScope.rowPath(for: Self.movedID, under: path)
    for scope in [path, path.appending(TrashListScope.listSegment), rowPath] {
      registry.tree = registry.tree.merging(nil, by: .scope, at: scope)
    }
    let target = TrashCommandTarget(
      items: SessionTrashView.items(of: session.connection), selection: .constant([Self.movedID]),
      actions: SessionTrashView.actions(for: session.connection) { errors.record($0) })
    target.register(at: path, into: &registry)

    #expect(registry.perform(TrashCommandVerb.putBack.id, at: rowPath))
    _ = await errors.next()

    #expect(session.connection.trashedSessions.map(\.id.rawValue) == [Self.olderID, Self.movedID])
  }
}

/// The Trash commands of one session list in a registry: the scope around
/// the list, the scope of the list and one row for each session of the
/// model.
@MainActor final class SessionListTrashBed {
  /// The registry.
  var registry = CommandRegistry()

  /// The target of the commands.
  let target = SessionListTrashTarget()

  /// The path of the scope around the list.
  let scopePath: FocusPath

  /// The path of the scope of the rows.
  let listPath: FocusPath

  /// The ids of the sessions of the calls that the commands started, in
  /// order.
  private(set) var startedIDs: [SessionId] = []

  /// The calls that the commands started and that no test ran yet.
  private var pending: [SessionListTrashTarget.Call] = []

  /// The number of runs of Show Trash.
  private(set) var shows = 0

  /// The ids that the list gave the host after a move, in order.
  private(set) var movedIDs: [SessionId] = []

  /// Registers the Trash commands of the session list of `connection`.
  ///
  /// - Parameters:
  ///   - connection: The connection model of the list.
  ///   - showsTrash: Whether the host gives a Show Trash action.
  init(connection: ConnectionModel, showsTrash: Bool = false) {
    scopePath = .root(SessionListTrashCommands.segment(for: connection))
    listPath = scopePath.appending(SessionListView.listSegment(for: connection))
    target.connection = connection
    target.start = { [unowned self] id, call in
      startedIDs.append(id)
      pending.append(call)
    }
    target.onMoved = { [unowned self] in movedIDs.append($0) }
    if showsTrash {
      target.showTrash = { [unowned self] in shows += 1 }
    }
    for path in [scopePath, listPath, rowPath(SessionTrashTests.movedID)] {
      registry.tree = registry.tree.merging(nil, by: .scope, at: path)
    }
    SessionListTrashCommands.register(
      target, canTrash: connection.canTrashSessions, at: scopePath, into: &registry)
  }

  /// The path of the row of a session.
  ///
  /// - Parameter id: The id of the session.
  /// - Returns: The path below the scope of the list.
  func rowPath(_ id: String) -> FocusPath {
    listPath.appending(SessionListView.rowSegment(for: SessionId(rawValue: id)))
  }

  /// Runs each call that the commands started, in order.
  ///
  /// - Throws: The error of a call.
  func runStartedCalls() async throws {
    let calls = pending
    pending = []
    for call in calls {
      try await call()
    }
  }
}

/// A wait for the next error that an `onError` closure gets. The wait ends
/// at the error, not at a time.
@MainActor final class ErrorWait {
  /// The errors that no wait took yet.
  private var unread: [any Error] = []

  /// The wait that waits for the next error, or `nil`.
  private var waiter: CheckedContinuation<any Error, Never>?

  /// Records an error, and ends the wait for it.
  ///
  /// - Parameter error: The error.
  func record(_ error: any Error) {
    guard let waiter else {
      unread.append(error)
      return
    }
    self.waiter = nil
    waiter.resume(returning: error)
  }

  /// Waits for the next error that no wait took.
  ///
  /// - Returns: The error.
  func next() async -> any Error {
    guard unread.isEmpty else { return unread.removeFirst() }
    return await withCheckedContinuation { waiter = $0 }
  }
}
