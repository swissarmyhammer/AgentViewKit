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

/// Command-N in the session picker (EditorKit 844842ec): the key goes to the
/// window as a typed key does, the key router runs `file.newItem` of the
/// window, and the `std.newItem` role of the scope around the list runs New
/// Session.
@Suite(.serialized, .hostedSerially) @MainActor struct SessionListNewSessionHostedTests {
  /// The segment of the scope of the window, where the app registers
  /// `file.newItem`.
  static let windowSegment = FocusSegment(kind: "window")

  /// A production change that fails this test: Command-N on a row of the
  /// list does not run the new session action of the list, or runs it two
  /// times.
  @Test func commandNInTheSessionListRunsTheNewSessionAction() async throws {
    let session = try await SessionPickerConnectionModelHostedTests.openSession()
    defer { session.close() }
    let system = CommandSystem()
    let window = FocusPath.root(Self.windowSegment)
    system.registry.register(.newItem(in: system), at: window)
    var newSessions = 0
    let calls = ReportRecorder<String?>()
    let harness = HostedViewHarness(
      SessionListView(connection: session.connection, onOpen: { _ in }, onNewSession: { newSessions += 1 })
        .environment(\.sessionListCallReport, calls.report)
        .commandScope(segment: Self.windowSegment)
        .commandKeyRouting()
        .commandSystem(system),
      size: SessionPickerConnectionModelHostedTests.listSize)
    defer { harness.close() }
    await harness.renderAfter { !calls.values.isEmpty }
    let list = window.appending(SessionListTrashCommands.segment(for: session.connection))
      .appending(SessionListView.listSegment(for: session.connection))
    let rows = SessionListNavigationHostedTests.listedIDs.map {
      list.appending(SessionListView.rowSegment(for: SessionId(rawValue: $0)))
    }
    try #require(system.geometry.requestFocus(at: rows[0]))
    harness.render()
    try #require(
      SessionListNavigationHostedTests.selectedRow(among: rows, in: system, harness: harness) == rows[0])

    try harness.sendKey("n", modifiers: .command)

    #expect(newSessions == 1)
  }
}
