import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// A hosted test of the path of the demo UI test of the Session menu: a
/// pointer click at the middle of the title of a permission card, then the
/// Session menu of the main menu bar at the focused path of the window.
@Suite(.serialized, .hostedSerially) @MainActor struct RequestCardClickMenuHostedTests {
  /// A production change that fails this test: a click on the title of a
  /// permission card leaves the focused path of the window outside the scope
  /// of the request, so the Session menu has no Approve Request or Reject
  /// Request row, or shows them disabled.
  @Test func aClickOnTheTitleOfAPermissionCardEnablesApproveAndRejectInTheSessionMenu() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let focus = FocusedPathProbe()
    let harness = RequestCardKeysHostedTests.mount(session, system: system, focus: focus)
    defer { harness.close() }
    let request = try await session.sendPermissionRequest(
      id: RequestCardKeysHostedTests.requestID, rendering: harness)
    let card = AgentCommandScopeHostedTests.path(of: AgentScopeKind.request(request), in: session.model)
    try #require(await waitForLiveBeacons([card], in: system))

    let point = try harness.windowCenter(of: PermissionView.titleIdentifier)
    try await harness.sendClick(atWindowPoint: point)
    _ = await ObservationWait.untilOutcome(within: .seconds(3)) { system.geometry.lastFocusMove != nil }
    await RunLoopBlockFence.afterPendingBlocks()
    harness.render()

    let responder = harness.window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil"
    let focused = focus.path
    let lastMove = system.geometry.lastFocusMove?.path
    let clickedAt = "\(point) in a window of \(harness.window.frame.size)"
    let menu = AgentMainMenuHostedTests.openMenu(
      .session, at: focused ?? FocusPath.root(FocusSegment(kind: "window")), in: system)
    let approve = AgentMainMenuHostedTests.item(of: .approvePending, in: menu.menu)
    let reject = AgentMainMenuHostedTests.item(of: .rejectPending, in: menu.menu)

    #expect(
      focused == card,
      "focused path read: \(String(describing: focused)); first responder: \(responder); last focus move: \(String(describing: lastMove)); click: \(clickedAt)")
    #expect(
      approve?.isEnabled == true && reject?.isEnabled == true,
      "first responder: \(responder); focused path read: \(String(describing: focused)); last focus move: \(String(describing: lastMove)); card: \(card); click: \(clickedAt)"
    )
  }
}
