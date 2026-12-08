import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// Tests for the text input rule of the standard Mac keys of a thread in a
/// window (decisions of the user, 2026-12-07, and of the coordinator,
/// 2026-12-08): while the composer has the focus, the key router gives
/// Option-Shift-Command-Right Arrow to the text view of the composer first
/// (`CommandDefinition.keysYieldToTextInput`), and Expand or Collapse All
/// stays available, so a menu click and the palette run it.
///
/// Each test mounts a thread with a composer, sends one message, and moves
/// the first responder of the window. Each step on the main actor is
/// followed by one render pass.
@Suite(.serialized, .hostedSerially) @MainActor struct ThreadStandardKeysHostedTests {
  /// Mounts a thread of one message with a composer.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - system: The command system of the window.
  /// - Returns: The harness.
  static func mountThread(
    of session: ScriptedSession, in system: CommandSystem
  ) async throws -> HostedViewHarness<some View> {
    let harness = AgentCommandScopeHostedTests.mount(
      session: session, system: system, outerScope: true, composer: PromptInputHostedTestModel())
    try await AgentCommandScopeHostedTests.sendScopeMessage(to: session, rendering: harness)
    return harness
  }

  /// A production change that fails this test: with the composer in edit,
  /// Option-Shift-Command-Right Arrow does not go to the text view of the
  /// composer first, so the key expands the rows in place of the key of the
  /// composer.
  @Test func theExpandAllKeyWithTheComposerInEditGoesToTheComposer() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = try await Self.mountThread(of: session, in: system)
    defer { harness.close() }
    let editor = try #require(harness.firstEditableTextView(of: NSTextView.self))
    try #require(harness.window.makeFirstResponder(editor))
    harness.render()
    try #require(harness.window.firstResponder === editor)

    let yields = system.registry.keyYieldsToTextInput(
      StandardChords.expandAll.asSequence, at: AgentCommandScopeHostedTests.path(of: session.model))

    #expect(yields)
  }

  /// A production change that fails this test: with the composer in edit,
  /// Expand or Collapse All is not available, so its menu item is off and a
  /// menu click does not run it.
  @Test func expandOrCollapseAllWithTheComposerInEditRunsFromTheMenu() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = try await Self.mountThread(of: session, in: system)
    defer { harness.close() }
    let editor = try #require(harness.firstEditableTextView(of: NSTextView.self))
    try #require(harness.window.makeFirstResponder(editor))
    harness.render()
    let path = AgentCommandScopeHostedTests.path(of: session.model)

    #expect(system.registry.availability(of: AgentCommandVerb.toggleExpandAll.id, at: path).isAvailable)
    #expect(system.registry.perform(AgentCommandVerb.toggleExpandAll.id, at: path))
  }

  /// A production change that fails this test: Option-Shift-Command-Right
  /// Arrow does not resolve to Expand or Collapse All when no text input has
  /// the focus.
  @Test func theExpandAllKeyWithNoTextInputResolvesToToggleExpandAll() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = try await Self.mountThread(of: session, in: system)
    defer { harness.close() }
    try #require(harness.window.makeFirstResponder(nil))
    harness.render()
    let path = AgentCommandScopeHostedTests.path(of: session.model)

    let resolution = system.registry.resolveKey(StandardChords.expandAll.asSequence, mode: .cua, at: path)

    #expect(resolution == .command(AgentCommandVerb.toggleExpandAll.id, scope: path))
  }
}
