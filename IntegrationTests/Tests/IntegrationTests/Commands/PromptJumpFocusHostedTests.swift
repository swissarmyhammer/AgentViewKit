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

  /// The number of paragraphs of a long reply: a reply much taller than the
  /// window.
  static let longReplyParagraphs = 80

  /// The number of long replies of each turn in the lazy test. The list
  /// keeps one mounted row above and below the rows in view
  /// (`TranscriptRowGeometry.keptRowMargin`), so with two replies the prompt
  /// row is out of that margin while the end of the last reply shows.
  static let longRepliesPerTurn = 2

  /// The text of a reply of `paragraphs` paragraphs.
  ///
  /// - Parameters:
  ///   - turn: The number of the turn.
  ///   - paragraphs: The number of paragraphs.
  /// - Returns: The text.
  static func reply(turn: Int, paragraphs: Int) -> String {
    (0..<paragraphs).map { "Reply \(turn), paragraph \($0)." }.joined(separator: "\n\n")
  }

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

  /// Sends ``turnCount`` turns from the agent: a prompt and its replies in
  /// each turn. Waits until the transcript holds each row, then renders.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - harness: The harness that renders the view after the wait.
  ///   - replies: The number of replies of each turn.
  ///   - paragraphs: The number of paragraphs of each reply.
  /// - Returns: The path of the item scope of each row, in transcript order.
  /// - Throws: The error of the transport.
  static func sendTurns(
    to session: ScriptedSession, rendering harness: HostedViewHarness<some View>, replies: Int = 1,
    paragraphs: Int = 1
  ) async throws -> [FocusPath] {
    let messages = (0..<turnCount).flatMap { turn in
      [
        AgentCommandScopeHostedTests.ChunkMessage(
          kind: "user_message_chunk", messageID: "prompt-\(turn)", text: "Prompt \(turn)")
      ]
        + (0..<replies).map { part in
          AgentCommandScopeHostedTests.ChunkMessage(
            kind: "agent_message_chunk", messageID: "reply-\(turn)-\(part)",
            text: reply(turn: turn, paragraphs: paragraphs))
        }
    }
    try await AgentCommandScopeHostedTests.send(messages, to: session)
    let model = session.model
    await harness.renderAfter { model.transcript.count >= (1 + replies) * turnCount }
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
  /// stays on the reply; the jump starts at the first row in view and not at
  /// the focused row; or the focus move does not wait until the lazy list
  /// made the prompt row.
  ///
  /// Each turn has a prompt and two replies, and each reply is much taller
  /// than the window. The rows are: prompt 0, 1, 2 for the first turn, 3, 4,
  /// 5 for the second turn, and 6, 7, 8 for the third turn. The test focuses
  /// the last reply at the bottom of the list, so the lazy list has not made
  /// the prompt row of its turn when the key comes.
  @Test func theGroupKeysAtAReplyRowMoveTheFocusToThePrompts() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = Self.mount(session: session, system: system)
    defer { harness.close() }
    let rows = try await Self.sendTurns(
      to: session, rendering: harness, replies: Self.longRepliesPerTurn, paragraphs: Self.longReplyParagraphs)
    try #require(rows.count == (1 + Self.longRepliesPerTurn) * Self.turnCount)
    try #require(await system.geometry.requestFocus(at: rows[8], within: BoundedWait.defaultBound))
    await harness.renderAfter { system.geometry.lastFocusMove?.path == rows[8] }
    try #require(system.geometry.rect(of: rows[6]) == nil, "the lazy list made the prompt row before the key")

    let lastPrompt = try await Self.sendOptionKey(.upArrow, to: harness, system: system)

    #expect(lastPrompt == rows[6])
    #expect(AgentNavigationHostedTests.focusedItem(among: rows, in: system, window: harness.window) == rows[6])

    let previous = try await Self.sendOptionKey(.upArrow, to: harness, system: system)

    #expect(previous == rows[3])
    #expect(AgentNavigationHostedTests.focusedItem(among: rows, in: system, window: harness.window) == rows[3])

    let next = try await Self.sendOptionKey(.downArrow, to: harness, system: system)

    #expect(next == rows[6])
    #expect(AgentNavigationHostedTests.focusedItem(among: rows, in: system, window: harness.window) == rows[6])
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
