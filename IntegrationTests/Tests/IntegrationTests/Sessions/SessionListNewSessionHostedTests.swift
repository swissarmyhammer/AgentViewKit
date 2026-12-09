import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// Counts the runs of the New actions of one window: the New Session action
/// of the list and the default New command of the app.
@MainActor private final class NewItemRuns {
  /// The number of runs of the New Session action of the list.
  var newSessions = 0

  /// The number of runs of the default New command of the app.
  var appDefaults = 0
}

/// The default New command of the app, bound at the window with `.offers`.
private nonisolated struct AppDefaultNewCommand: EditorCommands.Command {
  /// The runs that the command counts.
  let runs: NewItemRuns

  var id: CommandID { "test.appDefaultNew" }

  var title: String { "New Window" }

  func availability(in context: CommandContext) -> Availability { .available }

  func run(in context: CommandContext) -> Bool {
    MainActor.assumeIsolated { runs.appDefaults += 1 }
    return true
  }
}

/// Command-N in the session picker (EditorKit 844842ec): the key goes to the
/// window as a typed key does, the key router runs `file.newItem` of the
/// window, and the `std.newItem` role of the scope around the list runs New
/// Session. The window also binds a default New command of the app, so each
/// test shows that only New Session of the list runs.
@Suite(.serialized, .hostedSerially) @MainActor struct SessionListNewSessionHostedTests {
  /// The segment of the scope of the window, where the app registers
  /// `file.newItem` and its default.
  static let windowSegment = FocusSegment(kind: "window")

  /// The virtual key code of the N key (`kVK_ANSI_N`).
  static let nKeyCode: UInt16 = 0x2D

  /// The picker of a session in a window with `file.newItem`, the default
  /// New command of the app and the key router.
  struct Bed {
    /// The harness that shows the picker.
    let harness: HostedViewHarness<AnyView>

    /// The command system of the window.
    let system: CommandSystem

    /// The paths of the scopes of the rows of the listed sessions, in list
    /// order.
    let rows: [FocusPath]

    /// The path of the editor scope of the search field.
    let searchPath: FocusPath
  }

  /// Mounts the picker of `session`, and waits until the picker reports the
  /// end of its first refresh.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - runs: The runs that the New actions count.
  /// - Returns: The bed.
  private static func mount(_ session: ScriptedSession, runs: NewItemRuns) async -> Bed {
    let system = CommandSystem()
    let window = FocusPath.root(windowSegment)
    system.registry.register(.newItem(in: system), at: window)
    system.registry.bind(.newItem, to: AppDefaultNewCommand(runs: runs), policy: .offers, at: window)
    let calls = ReportRecorder<String?>()
    let harness = HostedViewHarness(
      AnyView(
        SessionListView(connection: session.connection, onOpen: { _ in }, onNewSession: { runs.newSessions += 1 })
          .environment(\.sessionListCallReport, calls.report)
          .commandScope(segment: windowSegment)
          .commandKeyRouting()
          .commandSystem(system)),
      size: SessionPickerConnectionModelHostedTests.listSize)
    await harness.renderAfter { !calls.values.isEmpty }
    let scope = window.appending(SessionListTrashCommands.segment(for: session.connection))
    let list = scope.appending(SessionListView.listSegment(for: session.connection))
    let rows = SessionListNavigationHostedTests.listedIDs.map {
      list.appending(SessionListView.rowSegment(for: SessionId(rawValue: $0)))
    }
    let search = scope.appending(FocusSegment(kind: "editor", id: SessionListView.searchIdentifier))
    return Bed(harness: harness, system: system, rows: rows, searchPath: search)
  }

  /// Presses Command-N in the window of `bed` through `NSApp.sendEvent(_:)`,
  /// as a typed key arrives: the key-equivalent monitor of the key router
  /// sees the key before AppKit gives it to the first responder, also when
  /// that is a text view. `HostedViewHarness.sendKey(_:modifiers:)` sends to
  /// the window and passes over that monitor.
  ///
  /// - Parameter bed: The bed.
  /// - Throws: An issue when AppKit makes no event.
  static func pressCommandN(in bed: Bed) throws {
    let event = try #require(
      NSEvent.makeKeyEvent(
        characters: "n", keyCode: nKeyCode, modifiers: .command, windowNumber: bed.harness.window.windowNumber))
    NSApp.sendEvent(event)
    bed.harness.render()
  }

  /// A production change that fails this test: Command-N on a row of the
  /// list does not run the new session action of the list, runs it two
  /// times, or runs the default of the app.
  @Test func commandNInTheSessionListRunsTheNewSessionAction() async throws {
    let session = try await SessionPickerConnectionModelHostedTests.openSession()
    defer { session.close() }
    let runs = NewItemRuns()
    let bed = await Self.mount(session, runs: runs)
    defer { bed.harness.close() }
    try #require(bed.system.geometry.requestFocus(at: bed.rows[0]))
    bed.harness.render()
    try #require(
      SessionListNavigationHostedTests.selectedRow(among: bed.rows, in: bed.system, harness: bed.harness)
        == bed.rows[0])

    try Self.pressCommandN(in: bed)

    #expect((runs.newSessions, runs.appDefaults) == (1, 0))
  }

  /// A production change that fails this test: Command-N in the search field
  /// of the list goes to the text field, runs the default of the app, or
  /// runs New Session two times.
  @Test func commandNInTheSearchFieldRunsTheNewSessionAction() async throws {
    let session = try await SessionPickerConnectionModelHostedTests.openSession()
    defer { session.close() }
    let runs = NewItemRuns()
    let bed = await Self.mount(session, runs: runs)
    defer { bed.harness.close() }
    let search = try SingleLineFieldChecks.textView(identifier: SessionListView.searchIdentifier, in: bed.harness)
    try #require(bed.system.geometry.requestFocus(at: bed.searchPath))
    bed.harness.render()
    try #require(bed.harness.window.firstResponder === search)

    try Self.pressCommandN(in: bed)

    #expect((runs.newSessions, runs.appDefaults) == (1, 0))
    #expect(search.string.isEmpty)
  }
}
