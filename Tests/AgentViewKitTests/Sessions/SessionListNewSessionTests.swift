import EditorCommands
import EditorCommandsUI
import FoundationModelsACP
import Testing

@testable import AgentViewKit

/// New Session of the session list (EditorKit 844842ec): the scope around the
/// list binds the `std.newItem` role to `agent.newSession` with `.offers`, and
/// the `file.newItem` command of the app at the window gives Command-N and
/// the File menu row.
@Suite @MainActor struct SessionListNewSessionTests {
  /// Command-N as a key sequence.
  static let newItemKey = KeySequence(canonical: StandardChords.newItem.rawValue)

  /// A production change that fails this test: the list binds no
  /// `std.newItem` role, or binds it to a command with another title.
  @Test func atTheSessionListTheRoleResolvesToNewSession() {
    let bed = SessionListNewSessionBed(hostAction: true)

    let answer = bed.system.registry.availableRole(.newItem, from: bed.rowPath)

    #expect(answer?.scope == bed.scopePath)
    #expect(answer?.command.id == SessionListNewSession.id)
    #expect(answer?.command.title == "New Session")
    #expect(bed.system.registry.row(of: .newItem, at: bed.rowPath)?.title == "New Session")
  }

  /// A production change that fails this test: `agent.newSession` gets a key
  /// of its own, a menu row or a context menu row.
  @Test func theCommandHasNoKeyAndNoMenuPlacement() throws {
    let bed = SessionListNewSessionBed(hostAction: true)

    let definition = try #require(bed.system.registry.definition(for: SessionListNewSession.id, at: bed.scopePath))

    #expect(definition.keys.isEmpty)
    #expect(definition.menu == nil)
    #expect(definition.contextMenu == nil)
    #expect(definition.icon == AgentSymbol.newSession)
  }

  /// A production change that fails this test: Command-N in the list does not
  /// run the new session action of the host, or runs the default of the app.
  @Test func commandNInTheListRunsTheNewSessionAction() {
    let bed = SessionListNewSessionBed(hostAction: true)

    #expect(bed.system.registry.performKey(Self.newItemKey, mode: .cua, at: bed.rowPath))

    #expect((bed.newSessionRuns, bed.defaultRuns) == (1, 0))
  }

  /// A production change that fails this test: with no new session action,
  /// the binding claims the role, or the command is available.
  @Test func withNoHostActionTheRoleFallsThroughToTheDefaultOfTheApp() {
    let bed = SessionListNewSessionBed(hostAction: false)

    let command = SessionListNewSessionCommand(target: bed.target)
    let answer = bed.system.registry.availableRole(.newItem, from: bed.rowPath)
    _ = bed.system.registry.performKey(Self.newItemKey, mode: .cua, at: bed.rowPath)

    #expect(command.availability(in: CommandContext(path: bed.rowPath)) == .noNewSessionAction)
    #expect(answer?.scope == bed.windowPath)
    #expect(bed.system.registry.row(of: .newItem, at: bed.rowPath)?.title == AppDefaultNewCommand.title)
    #expect((bed.newSessionRuns, bed.defaultRuns) == (0, 1))
  }

  /// A production change that fails this test: a command whose list is gone
  /// is available, or its run reports a run.
  @Test func withNoListTheCommandIsUnavailableAndDeclines() {
    var target: SessionListNewSessionTarget? = SessionListNewSessionTarget()
    target?.action = {}
    let command = SessionListNewSessionCommand(target: target)
    target = nil
    let context = CommandContext(path: FocusPath.root(FocusSegment(kind: "window")))

    #expect(command.availability(in: context) == .sessionListNotShown)
    #expect(!command.run(in: context))
  }

  /// A production change that fails this test: the deregistration keeps the
  /// command or the role binding at the scope.
  @Test func theDeregistrationRemovesTheCommandAndTheRole() {
    let bed = SessionListNewSessionBed(hostAction: true)

    SessionListNewSession.deregister(at: bed.scopePath, from: &bed.system.registry)

    #expect(bed.system.registry.definition(for: SessionListNewSession.id, at: bed.scopePath) == nil)
    #expect(bed.system.registry.roleBinding(for: .newItem, at: bed.scopePath) == nil)
  }
}

/// The default New command of the app, bound at the window with `.offers`.
private nonisolated struct AppDefaultNewCommand: EditorCommands.Command {
  /// The title of the command.
  static let title = "New Window"

  /// Counts the runs.
  let onRun: @Sendable @MainActor () -> Void

  var id: CommandID { "test.appDefaultNew" }

  var title: String { Self.title }

  func availability(in context: CommandContext) -> Availability { .available }

  func run(in context: CommandContext) -> Bool {
    MainActor.assumeIsolated { onRun() }
    return true
  }
}

/// New Session of one session list in a command system: a window with
/// `file.newItem` and a default of the app, the scope around the list, the
/// scope of the list and one row.
@MainActor final class SessionListNewSessionBed {
  /// The command system.
  let system = CommandSystem()

  /// The target of New Session.
  let target = SessionListNewSessionTarget()

  /// The path of the window.
  let windowPath = FocusPath.root(FocusSegment(kind: "window"))

  /// The path of the scope around the list.
  let scopePath: FocusPath

  /// The path of one row of the list.
  let rowPath: FocusPath

  /// The number of runs of the new session action.
  private(set) var newSessionRuns = 0

  /// The number of runs of the default of the app.
  private(set) var defaultRuns = 0

  /// Registers `file.newItem` and the default of the app at the window, and
  /// New Session at the scope around the list.
  ///
  /// - Parameter hostAction: Whether the host gives a new session action.
  init(hostAction: Bool) {
    scopePath = windowPath.appending(FocusSegment(kind: SessionListTrashCommands.segmentKind, id: "1"))
    let listPath = scopePath.appending(FocusSegment(kind: SessionListView.listKind, id: "1"))
    rowPath = listPath.appending(SessionListView.rowSegment(for: SessionId(rawValue: "s1")))
    if hostAction {
      target.action = { [unowned self] in newSessionRuns += 1 }
    }
    var registry = CommandRegistry()
    for path in [windowPath, scopePath, listPath, rowPath] {
      registry.tree = registry.tree.merging(nil, by: .scope, at: path)
    }
    registry.register(.newItem(in: system), at: windowPath)
    registry.bind(
      .newItem, to: AppDefaultNewCommand { [unowned self] in defaultRuns += 1 }, policy: .offers, at: windowPath)
    SessionListNewSession.register(target, at: scopePath, into: &registry)
    system.registry = registry
  }
}
