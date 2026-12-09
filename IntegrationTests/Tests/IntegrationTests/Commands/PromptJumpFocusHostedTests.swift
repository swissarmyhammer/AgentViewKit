import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// Tests for the focus of Previous Prompt and Next Prompt in a window (card
/// ^by0sx76).
///
/// The keys of the jumps are the keys of the EditorKit role previous and
/// next group: Option-Up Arrow and Option-Down Arrow in CUA. From a focused
/// row, a jump moves the focus to the prompt row, as `nav.previousGroup` and
/// `nav.nextGroup` move the focus into the group. In the composer, the keys
/// keep their text meaning.
///
/// Each test mounts a thread under the key router of EditorKit
/// (`.commandKeyRouting()`), so each key goes through the router as a key
/// event. Each wait has a bound, and it ends at the first fact that tells the
/// result: a wait for a focus move ends at the next focus move, to the prompt
/// or to another place.
@Suite(.serialized, .hostedSerially) @MainActor struct PromptJumpFocusHostedTests {
  /// The number of turns of the thread: a prompt and a reply in each turn.
  static let turnCount = 3

  /// The text of the composer in the caret test: two paragraphs.
  static let composerText = "First line\nSecond line"

  /// Shows the thread view of a session under the key router of the window,
  /// with a composer when the test gives one.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - system: The command system of the window.
  ///   - composer: The text of the composer, or `nil` for no composer.
  /// - Returns: The harness.
  static func mount(
    session: ScriptedSession, system: CommandSystem, composer: PromptInputHostedTestModel? = nil
  ) -> HostedViewHarness<some View> {
    HostedViewHarness(size: AgentCommandScopeHostedTests.windowSize) {
      AgentThreadView(session: session.model, connection: session.connection) {
        if let composer {
          PromptInputHost(model: composer)
        }
      }
      .environment(\.sessionModel, session.model)
      .commandKeyRouting()
      .commandSystem(system)
      .transaction { $0.disablesAnimations = true }
    }
  }

  /// Sends ``turnCount`` turns from the agent: a prompt and a reply in each
  /// turn. Waits until the transcript holds each row, then renders.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - harness: The harness that renders the view after the wait.
  /// - Returns: The path of the item scope of each row, in transcript order.
  /// - Throws: The error of the transport.
  static func sendTurns(
    to session: ScriptedSession, rendering harness: HostedViewHarness<some View>
  ) async throws -> [FocusPath] {
    let messages = (0..<turnCount).flatMap { turn in
      [
        AgentCommandScopeHostedTests.ChunkMessage(
          kind: "user_message_chunk", messageID: "prompt-\(turn)", text: "Prompt \(turn)"),
        AgentCommandScopeHostedTests.ChunkMessage(
          kind: "agent_message_chunk", messageID: "reply-\(turn)", text: "Reply \(turn)"),
      ]
    }
    try await AgentCommandScopeHostedTests.send(messages, to: session)
    let model = session.model
    await harness.renderAfter { model.transcript.count >= 2 * turnCount }
    return model.transcript.map {
      AgentCommandScopeHostedTests.path(of: AgentScopeKind.message(rowKey: $0.rowKey), in: model)
    }
  }

  /// Sends `key` with Option through the key router, and waits for the
  /// next focus move.
  ///
  /// - Parameters:
  ///   - key: The arrow key.
  ///   - harness: The harness of the thread.
  ///   - system: The command system of the window.
  /// - Returns: The path of the focus move, or `nil` when the focus did not
  ///   move before the bound.
  /// - Throws: The error of the key.
  static func sendOptionKey(
    _ key: KeyEquivalent, to harness: HostedViewHarness<some View>, system: CommandSystem
  ) async throws -> FocusPath? {
    let before = system.geometry.lastFocusMove?.number ?? 0
    try harness.sendKey(key, modifiers: .option)
    await harness.renderAfter { (system.geometry.lastFocusMove?.number ?? 0) > before }
    return system.geometry.lastFocusMove?.path
  }

  /// A production change that fails this test: Option-Up Arrow or
  /// Option-Down Arrow at a focused reply row only scrolls, so the focus
  /// stays on the reply; or the jump starts at the first row in view and not
  /// at the focused row.
  @Test func theGroupKeysAtAReplyRowMoveTheFocusToThePrompts() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session: session, system: system)
    defer { harness.close() }
    let rows = try await Self.sendTurns(to: session, rendering: harness)
    try #require(rows.count == 2 * Self.turnCount)
    try #require(await system.geometry.requestFocus(at: rows[3], within: BoundedWait.defaultBound))
    await harness.renderAfter { system.geometry.lastFocusMove?.path == rows[3] }

    let previous = try await Self.sendOptionKey(.upArrow, to: harness, system: system)

    #expect(previous == rows[2])
    #expect(AgentNavigationHostedTests.focusedItem(among: rows, in: system, window: harness.window) == rows[2])

    let next = try await Self.sendOptionKey(.downArrow, to: harness, system: system)

    #expect(next == rows[4])
    #expect(AgentNavigationHostedTests.focusedItem(among: rows, in: system, window: harness.window) == rows[4])
  }

  /// A production change that fails this test: Option-Up Arrow in the
  /// composer goes to a command of the thread, so the caret of the composer
  /// does not move to the start of its paragraph.
  @Test func optionUpArrowInTheComposerMovesTheCaret() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let composer = PromptInputHostedTestModel(text: Self.composerText)
    let harness = Self.mount(session: session, system: system, composer: composer)
    defer { harness.close() }
    _ = try await Self.sendTurns(to: session, rendering: harness)
    let editor = try #require(harness.firstEditableTextView(of: NSTextView.self))
    try #require(harness.window.makeFirstResponder(editor))
    let end = (editor.string as NSString).length
    editor.setSelectedRange(NSRange(location: end, length: 0))
    harness.render()
    try #require(editor.selectedRange().location == end)

    try harness.sendKey(.upArrow, modifiers: .option)

    #expect(harness.window.firstResponder === editor)
    #expect(editor.selectedRange().location < end)
  }
}
