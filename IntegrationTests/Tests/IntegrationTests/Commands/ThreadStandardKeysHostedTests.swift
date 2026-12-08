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
/// window (decision of the user, 2026-12-07): the mount of the thread scope
/// gives the path of the text input that has the focus to its target, so
/// Option-Command-Right Arrow stays the key of the composer while the
/// composer has the focus.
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

  /// A production change that fails this test: the mount of the thread scope
  /// does not give the path of the composer in edit to its target, so
  /// Option-Command-Right Arrow expands the rows in place of the key of the
  /// composer.
  @Test func optionCommandRightArrowWithTheComposerInEditIsNotTaken() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = try await Self.mountThread(of: session, in: system)
    defer { harness.close() }
    let editor = try #require(harness.firstEditableTextView(of: NSTextView.self))
    try #require(harness.window.makeFirstResponder(editor))
    harness.render()

    let resolution = system.registry.resolveKey(
      AgentKeymap.toggleExpandAll.asSequence, mode: .cua,
      at: AgentCommandScopeHostedTests.path(of: session.model))

    #expect(resolution == .unbound)
  }

  /// A production change that fails this test: Option-Command-Right Arrow
  /// does not resolve to Expand or Collapse All when no text input has the
  /// focus.
  @Test func optionCommandRightArrowWithNoTextInputResolvesToToggleExpandAll() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let system = CommandSystem()
    let harness = try await Self.mountThread(of: session, in: system)
    defer { harness.close() }
    try #require(harness.window.makeFirstResponder(nil))
    harness.render()
    let path = AgentCommandScopeHostedTests.path(of: session.model)

    let resolution = system.registry.resolveKey(AgentKeymap.toggleExpandAll.asSequence, mode: .cua, at: path)

    #expect(resolution == .command(AgentCommandVerb.toggleExpandAll.id, scope: path))
  }
}
