import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// A hosted twin of the demo UI test of two waiting requests: a pointer
/// press on the title of the first card, a pointer press on Next of the deck,
/// a pointer press on the title of the second card, then the Approve Request
/// row of the Session menu at the focused path of the window.
///
/// Only the front card of the deck takes a click, so the second card comes to
/// the front with Next, as it does for a person. Each press is a queued mouse
/// event that the window receives (`HostedViewHarness.sendClick`). The first
/// responder after each press is in the failure message. This harness mounts
/// SwiftUI content in a window that is ordered in behind every window, so the
/// first responder is whatever view the press made first responder: when it
/// is the hosting view of the whole window, the test shows the case of the
/// demo, the pane-wide hosting view that stays first responder, and a second
/// press then fires no first-responder change.
@Suite(.serialized, .hostedSerially) @MainActor struct RequestCardSecondClickMenuHostedTests {
  /// The JSON-RPC id of the request on the first card.
  static let firstID = 100

  /// The JSON-RPC id of the request on the second card.
  static let secondID = 101

  /// The params of a permission request with the title `title`.
  ///
  /// - Parameter title: The title of the card.
  /// - Returns: The JSON text of the params.
  static func params(titled title: String) -> String {
    #"""
    {"sessionId": "\#(ScriptedSession.sessionID)", "title": "\#(title)",
     "options": [{"optionId": "yes", "name": "Allow", "kind": "allow_once"},
                 {"optionId": "no", "name": "Reject", "kind": "reject_once"}]}
    """#
  }

  /// The known issue of the path after a press on stacked cards.
  static let knownIssue: Comment =
    "a press on the front of stacked same-frame cards publishes the path of the card behind: EditorKit standInResponder (frame equality)"

  /// The class name of the first responder of the window.
  private static func responderName(in harness: HostedViewHarness<some View>) -> String {
    harness.window.firstResponder.map { String(describing: type(of: $0)) } ?? "nil"
  }

  /// A production change that fails this test: the Approve Request row of
  /// the Session menu answers the first request, or the second request
  /// stays pending. The path assertions are a known issue until EditorKit
  /// stops a card behind from taking the stand-in of the front card.
  ///
  /// The deck shows one card at full size, and only that card takes a press:
  /// the cards behind it show their top edges. So there is no case with two
  /// presses and no Next between them.
  @Test func aSecondClickOnAnotherCardMakesApproveRequestAnswerThatCard() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let focus = FocusedPathProbe()
    let harness = RequestCardKeysHostedTests.mount(session, system: system, focus: focus)
    defer { harness.close() }
    try await session.sendInOrder([
      .init(
        method: ScriptedSession.permissionMethod, id: Self.firstID, params: Self.params(titled: "Edit a.swift")),
      .init(
        method: ScriptedSession.permissionMethod, id: Self.secondID, params: Self.params(titled: "Edit b.swift")),
    ])
    harness.render()
    let requests = session.model.pendingPermissions
    try #require(requests.count == 2)
    let first = requests[0]
    let second = requests[1]
    let firstCard = AgentCommandScopeHostedTests.path(of: AgentScopeKind.request(first.id), in: session.model)
    let secondCard = AgentCommandScopeHostedTests.path(of: AgentScopeKind.request(second.id), in: session.model)
    try #require(await waitForLiveBeacons([firstCard, secondCard], in: system))

    /// Waits for the move of the focus, then for the focused path to reach
    /// `card` when there is one, which the menu bar reads one step after the move.
    func settle(on card: FocusPath? = nil) async {
      _ = await ObservationWait.untilOutcome(within: .seconds(2)) { system.geometry.lastFocusMove != nil }
      _ = await ObservationWait.untilOutcome(within: .seconds(2)) { card == nil || focus.path == card }
      await RunLoopBlockFence.afterPendingBlocks()
      harness.render()
    }

    let beforeFirst =
      "before any press: first responder \(Self.responderName(in: harness)); focused path \(String(describing: focus.path)); first card \(firstCard)"
    try await harness.sendClick(atWindowPoint: try harness.windowCenter(of: PermissionView.titleIdentifier))
    await settle(on: firstCard)
    let afterFirst =
      "after the press on the first title: first responder \(Self.responderName(in: harness)); focused path \(String(describing: focus.path)); last focus move \(String(describing: system.geometry.lastFocusMove?.path))"
    withKnownIssue(Self.knownIssue) {
      #expect(focus.path == firstCard, "\(beforeFirst); \(afterFirst)")
    }

    try await harness.sendClick(identifier: RequestDeck.nextIdentifier)
    await settle()
    try #require(session.model.frontRequestID == second.id, "Next did not bring the second card to the front")

    try await harness.sendClick(atWindowPoint: try harness.windowCenter(of: PermissionView.titleIdentifier))
    await settle(on: secondCard)
    let afterSecond =
      "after the press on the second title: first responder \(Self.responderName(in: harness)); focused path \(String(describing: focus.path)); last focus move \(String(describing: system.geometry.lastFocusMove?.path))"
    withKnownIssue(Self.knownIssue, isIntermittent: true) {
      #expect(focus.path == secondCard, "\(afterFirst); \(afterSecond); second card \(secondCard)")
    }

    let menu = AgentMainMenuHostedTests.openMenu(
      .session, at: focus.path ?? FocusPath.root(FocusSegment(kind: "window")), in: system)
    let approve = try #require(
      AgentMainMenuHostedTests.item(of: .approvePending, in: menu.menu), "The Session menu has no Approve Request row")
    try #require(approve.isEnabled, "Approve Request is disabled; \(afterFirst); \(afterSecond)")
    try #require(NSApp.sendAction(try #require(approve.action), to: approve.target, from: approve))
    harness.render()

    let answered = await session.result(ofRequest: Self.secondID)
    let message = "\(afterFirst); \(afterSecond)"
    #expect(answered?["outcome"]?["optionId"] == .string("yes"), "The second request got no allow answer; \(message)")
    #expect(
      RequestCardKeysHostedTests.responses(in: session, to: Self.firstID).isEmpty,
      "The first request was answered by Approve Request; \(message)")
    #expect(
      session.model.pendingPermissions.map(\.id) == [first.id], "Pending after approve: \(session.model.pendingPermissions.map(\.id)); \(message)")
  }
}
