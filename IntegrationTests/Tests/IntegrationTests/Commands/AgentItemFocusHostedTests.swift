@testable import AgentViewKit
import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import EditorCommandsUI

/// Tests for the first responder of an item of a thread that a `nav.*` move
/// or a jump focuses (AVK-7d).
///
/// The item has no focusable view of its own, so EditorKit gives the focus
/// to the beacon of the item scope.
@Suite(.serialized, .hostedSerially) @MainActor struct AgentItemFocusHostedTests {
  /// The kind of an item of a thread.
  enum ItemKind: CaseIterable, Sendable {
    /// A message row.
    case message
    /// A tool call card.
    case toolCall
    /// An open tool call card that shows its raw input in a JSON code block,
    /// an editor that can take the focus.
    case openToolCallWithInput
    /// A permission request card of the deck.
    case request
  }

  /// The way the focus lands on an item.
  enum FocusLanding: CaseIterable, Sendable {
    /// A `nav.*` move, which EditorKit lands with `requestFocus(at:)`.
    case nav
    /// A jump, which commits the jump label of the item.
    case jump
  }

  /// The JSON-RPC id of the permission request of the request card.
  static let requestID = 100

  /// The first responder of a window, with the area of the focused scope.
  struct FocusedItem {
    /// The first responder of the window.
    let responder: NSView

    /// The rect of the scope, in the window space of EditorKit.
    let itemRect: CGRect
  }

  /// Waits for the beacon of `scope`, lands the focus with `land`, and reads
  /// the first responder of the window of `harness` and the area of `scope`.
  ///
  /// - Parameters:
  ///   - scope: The path of the scope that the focus lands on.
  ///   - system: The command system of the window.
  ///   - harness: The harness that shows the scope.
  ///   - land: Lands the focus on the scope.
  /// - Returns: The first responder, with the area of the scope.
  /// - Throws: An issue when the beacon never goes live or the focus does
  ///   not land.
  static func focusedItem(
    at scope: FocusPath, in system: CommandSystem, harness: HostedViewHarness<some View>,
    by land: () throws -> Void
  ) async throws -> FocusedItem {
    try #require(await waitForLiveBeacons([scope], in: system))
    try land()
    await RunLoopBlockFence.afterPendingBlocks()
    harness.render()
    let responder = try #require(harness.window.firstResponder as? NSView)
    let itemRect = try #require(system.geometry.rect(of: scope))
    return FocusedItem(responder: responder, itemRect: itemRect)
  }

  /// Shows one item of `kind`, lands the focus on it by `landing`, and gives
  /// the focused item to `inspect`.
  ///
  /// - Parameters:
  ///   - kind: The kind of the item.
  ///   - landing: The way the focus lands on the item.
  ///   - isFocusEffectEnabled: `false` to apply `.focusEffectDisabled()`
  ///     above the thread.
  ///   - inspect: The checks on the focused item.
  /// - Throws: The error of the transport, or an issue when the focus does
  ///   not land.
  static func inspectFocusedItem(
    _ kind: ItemKind, landedBy landing: FocusLanding, isFocusEffectEnabled: Bool = true,
    _ inspect: (FocusedItem) throws -> Void
  ) async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = AgentCommandScopeHostedTests.mount(
      session: session, system: system, outerScope: true, isFocusEffectEnabled: isFocusEffectEnabled,
      expandedBlocks: kind == .openToolCallWithInput ? ExpandedBlocksStore { _ in true } : nil)
    defer { harness.close() }
    let thread = AgentCommandScopeHostedTests.path(of: session.model)
    let segment = try await sendItem(kind, to: session, rendering: harness)
    let item = AgentCommandScopeHostedTests.path(of: segment, in: session.model)

    try inspect(
      try await focusedItem(at: item, in: system, harness: harness) {
        try land(on: item, in: thread, system: system, by: landing)
      })
  }

  /// Sends one item of `kind` from the agent, and renders `mount` after the
  /// session model holds it.
  ///
  /// - Parameters:
  ///   - kind: The kind of the item.
  ///   - session: The scripted session.
  ///   - mount: The mount that renders the view.
  /// - Returns: The segment of the item scope.
  /// - Throws: The error of the transport.
  static func sendItem(
    _ kind: ItemKind, to session: ScriptedSession, rendering mount: some RenderedMount
  ) async throws -> FocusSegment {
    switch kind {
    case .message:
      try await AgentCommandScopeHostedTests.sendScopeMessage(to: session, rendering: mount)
      return AgentScopeKind.message(rowKey: try #require(session.model.transcript.first).rowKey)
    case .toolCall:
      let toolCall = try await AgentScopeSubjectHostedTests.sendScopeToolCall(to: session, rendering: mount)
      return AgentScopeKind.toolCall(toolCall.toolCallId.rawValue)
    case .openToolCallWithInput:
      let toolCall = try await sendToolCallWithInput(to: session, rendering: mount)
      return AgentScopeKind.toolCall(toolCall.toolCallId.rawValue)
    case .request:
      return AgentScopeKind.request(try await session.sendPermissionRequest(id: requestID, rendering: mount))
    }
  }

  /// The raw input of the open tool call card.
  static let toolCallInput: JSONValue = .object(["path": .string("README.md")])

  /// Sends one tool call with a raw input from the agent, and renders
  /// `mount` after the session model holds its input.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - mount: The mount that renders the view.
  /// - Returns: The entry of the tool call.
  /// - Throws: The error of the transport.
  static func sendToolCallWithInput(
    to session: ScriptedSession, rendering mount: some RenderedMount
  ) async throws -> ToolCallEntry {
    let title = AgentScopeSubjectHostedTests.toolCallTitle
    try await session.send(
      update: .toolCallUpdate(
        ToolCallUpdate(
          toolCallId: ToolCallId(rawValue: title), rawInput: .value(toolCallInput), status: .value(.inProgress),
          title: .value(title))))
    let model = session.model
    await mount.renderAfter {
      BackgroundRunsHostedTests.toolCall(id: title, in: model)?.rawInput != nil
    }
    return try #require(BackgroundRunsHostedTests.toolCall(id: title, in: model))
  }

  /// Lands the focus on `item` by `landing`.
  ///
  /// - Parameters:
  ///   - item: The path of the item scope.
  ///   - thread: The path of the thread scope, the layer of the jump.
  ///   - system: The command system of the window.
  ///   - landing: The way the focus lands.
  /// - Throws: An issue when EditorKit does not land the focus.
  static func land(on item: FocusPath, in thread: FocusPath, system: CommandSystem, by landing: FocusLanding) throws {
    switch landing {
    case .nav:
      try #require(system.geometry.requestFocus(at: item))
    case .jump:
      let jump = JumpModeController(system: system)
      try #require(jump.activate(layer: thread))
      try #require(jump.commit(item))
    }
  }

  /// The first responder covers the focused item, by each way the focus lands.
  @Test(arguments: ItemKind.allCases, FocusLanding.allCases)
  func theFirstResponderCoversAFocusedItem(kind: ItemKind, landing: FocusLanding) async throws {
    try await Self.inspectFocusedItem(kind, landedBy: landing) { focused in
      #expect(WindowSpace.rect(of: focused.responder) == focused.itemRect)
    }
  }

  /// The beacon of a message or a tool call holds the focus: neither has a
  /// focusable view of its own.
  ///
  /// A production change that fails this test for an open tool call card:
  /// the JSON code block of the raw input has no nested code block scope,
  /// so its editor takes the focus of a landing on the card, and not the
  /// beacon (Testudo UI run).
  @Test(arguments: [ItemKind.message, .toolCall, .openToolCallWithInput], FocusLanding.allCases)
  func theBeaconOfAnItemWithNoFocusableViewHoldsTheFocus(kind: ItemKind, landing: FocusLanding) async throws {
    try await Self.inspectFocusedItem(kind, landedBy: landing) { focused in
      #expect(focused.responder is GeometryProbeView)
    }
  }

  /// A production change that fails this test: a message or a tool call, an
  /// item with no surface of its own, loses the focus ring of its scope
  /// (style.md, "Selection and focus").
  @Test(arguments: [ItemKind.message, .toolCall])
  func aFocusedItemWithNoSurfaceShowsItsScopeRing(kind: ItemKind) async throws {
    try await Self.inspectFocusedItem(kind, landedBy: .nav) { focused in
      let beacon = try #require(focused.responder as? GeometryProbeView)
      #expect(beacon.focusIndicator.showsRing)
    }
  }

  /// The scope of a user message holds the whole row: the message, with its
  /// header and its text, and the send state below it. The focus ring of the
  /// scope stands on the frame of the scope, so it goes around all of them.
  ///
  /// The frames are screen frames: the frame of the beacon of the scope,
  /// which has the frame of the scope, and the accessibility frames of the
  /// message and of its send state.
  ///
  /// A production change that fails this test: the send state of a user
  /// message is outside the item scope of the message, so the ring of a
  /// focused message cuts it off.
  @Test func theScopeOfAUserMessageHoldsItsTextAndItsSendState() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = AgentCommandScopeHostedTests.mount(session: session, system: system, outerScope: true)
    defer { harness.close() }
    let item = AgentCommandScopeHostedTests.path(
      of: try await Self.sendItem(.message, to: session, rendering: harness), in: session.model)
    try #require(await waitForLiveBeacons([item], in: system))
    let key = try #require(session.model.transcript.first).rowKey

    let probe = try #require(system.geometry.newestProbe(at: item) as? GeometryProbeView)
    let scope = harness.window.convertToScreen(probe.convert(probe.bounds, to: nil))
    let message = try #require(harness.frame(identifier: MessageRole.user.messageIdentifier(for: key)))
    let sendState = try #require(harness.frame(identifier: UserMessageView.sendStateIdentifier(for: key)))

    #expect(scope.contains(message), "scope \(scope), message \(message)")
    #expect(scope.contains(sendState), "scope \(scope), send state \(sendState)")
  }

  /// `.focusEffectDisabled()` above the thread leaves the focus on the item.
  @Test(arguments: ItemKind.allCases)
  func theFocusLandsOnAnItemUnderFocusEffectDisabled(kind: ItemKind) async throws {
    try await Self.inspectFocusedItem(kind, landedBy: .nav, isFocusEffectEnabled: false) { focused in
      #expect(WindowSpace.rect(of: focused.responder) == focused.itemRect)
    }
  }
}
