import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import SwiftUI
import Testing

@testable import AgentViewKit

/// Hosted tests of Command-C in a thread whose message holds a text view: the
/// key of the role `std.copy` goes to a text view that has a selection, before
/// the role walk (EditorKit 0da5a61b, `RoleBinding.yieldsToFirstResponder`),
/// and with no selection it runs the copy binding of the transcript scope,
/// Copy Message.
///
/// The tests send the key through the application, as a typed key goes, so
/// each one takes the key focus and the suite runs under `.hostedSerially`.
@Suite(.serialized, .hostedSerially) @MainActor struct AgentCopyKeyHostedTests {
  /// The text that the text view holds.
  static let text = "Hello world"

  /// The selected start of ``text``.
  static let selection = NSRange(location: 0, length: 5)

  /// The key that the edit roles have, and that the menu row of Copy shows.
  static let copyChord: KeyChord = "⌘C"

  /// The height of the text view in the message.
  static let textViewHeight: CGFloat = 20

  /// A thread with one message, under the key router, and a text view that
  /// is the first responder inside the message.
  struct Bed {
    /// The harness that shows the window.
    let harness: HostedViewHarness<AnyView>

    /// The text view in the message.
    let textView: NSTextView

    /// Mounts the thread, focuses its message, and gives the focus to a text
    /// view that holds ``AgentCopyKeyHostedTests/text`` with `range` selected.
    ///
    /// - Parameters:
    ///   - session: The scripted session.
    ///   - system: The command system of the window.
    ///   - pasteboard: The pasteboard of Copy Message.
    ///   - range: The selected range of the text view.
    init(
      session: ScriptedSession, system: CommandSystem, pasteboard: NSPasteboard, selecting range: NSRange
    ) async throws {
      let model = session.model
      harness = HostedViewHarness(
        AnyView(
          AgentThreadView(session: model)
            .commandKeyRouting()
            .commandSystem(system)
            .environment(\.sessionModel, model)
            .transformEnvironment(\.pasteboard) { $0 = pasteboard }
            .transaction { $0.disablesAnimations = true }),
        size: AgentCommandScopeHostedTests.windowSize)
      try await AgentCommandScopeHostedTests.sendScopeMessage(to: session, rendering: harness)
      let entry = try #require(model.transcript.first)
      let message = AgentCommandScopeHostedTests.path(
        of: AgentScopeKind.message(rowKey: entry.rowKey), in: model)
      let transcript = AgentKeyScope.transcript.path(inThreadAt: AgentCommandScopeHostedTests.path(of: model))
      system.registry.bindKey(
        AgentCopyKeyHostedTests.copyChord.asSequence, to: .role(.copy), mode: .cua, at: transcript)
      try #require(system.geometry.requestFocus(at: message))
      harness.render()
      let rect = try #require(system.geometry.rect(of: message))
      textView = NSTextView(
        frame: CGRect(
          x: rect.minX, y: rect.minY, width: rect.width, height: AgentCopyKeyHostedTests.textViewHeight))
      textView.string = AgentCopyKeyHostedTests.text
      textView.setSelectedRange(range)
      harness.hostingView.addSubview(textView)
      try #require(harness.window.makeFirstResponder(textView))
    }
  }

  /// Runs `body` with the general pasteboard of the text view put back as it
  /// was, and an isolated pasteboard for Copy Message.
  private func keepingPasteboards(
    _ body: (NSPasteboard) async throws -> Void
  ) async throws {
    let general = NSPasteboard.general
    let saved = general.string(forType: .string)
    defer {
      general.clearContents()
      if let saved { general.setString(saved, forType: .string) }
    }
    general.clearContents()
    try await NSPasteboard.withIsolatedAsync(body)
  }

  /// A production change that fails this test: Command-C runs Copy Message of
  /// the transcript scope while a text view of the message holds a selection,
  /// so the whole message is copied and not the selected text.
  @Test func commandCWithTextSelectedCopiesTheSelectedText() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    try await keepingPasteboards { messagePasteboard in
      let bed = try await Bed(
        session: session, system: CommandSystem(), pasteboard: messagePasteboard,
        selecting: Self.selection)
      defer { bed.harness.close() }

      try bed.harness.sendKey("c", modifiers: .command)

      #expect(NSPasteboard.general.string(forType: .string) == "Hello")
      #expect(messagePasteboard.string(forType: .string) == nil)
    }
  }

  /// A production change that fails this test: the text view takes Command-C
  /// with nothing selected, so Copy Message does not run.
  @Test func commandCWithNothingSelectedRunsCopyMessage() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    try await keepingPasteboards { messagePasteboard in
      let bed = try await Bed(
        session: session, system: CommandSystem(), pasteboard: messagePasteboard,
        selecting: NSRange(location: 3, length: 0))
      defer { bed.harness.close() }

      try bed.harness.sendKey("c", modifiers: .command)

      #expect(messagePasteboard.string(forType: .string) == AgentCommandScopeHostedTests.message)
      #expect(NSPasteboard.general.string(forType: .string) == nil)
    }
  }
}
