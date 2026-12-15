import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// A text view in a field of the thread, with its text selected.
///
/// The view is a representable inside a command scope, as each text view of
/// the kit is, so the focus of the window stays in a scope of the thread
/// while the text view is the first responder.
private struct SelectedTextField: NSViewRepresentable {
  /// The segment of the scope of the field.
  static let segment = FocusSegment(kind: "copyKeyField", id: "field")

  /// The text that the text view holds.
  static let text = "Hello world"

  /// The selected start of ``text``.
  static let selection = NSRange(location: 0, length: 5)

  /// The box that gets the text view.
  let box: TextViewBox

  func makeNSView(context: Context) -> NSTextView {
    let textView = NSTextView()
    textView.string = Self.text
    textView.setSelectedRange(Self.selection)
    box.textView = textView
    return textView
  }

  func updateNSView(_ nsView: NSTextView, context: Context) {}
}

/// Holds the text view that ``SelectedTextField`` made.
@MainActor private final class TextViewBox {
  /// The text view, once the field has made it.
  var textView: NSTextView?
}

/// Hosted tests of Command-C in a thread, through the key router of the
/// window (`.commandKeyRouting()`): the key of the role `std.copy` goes to a
/// text view that has a selection, before the role walk (EditorKit 0da5a61b,
/// `RoleBinding.yieldsToFirstResponder`), and on a focused message it runs
/// the copy binding of the transcript scope, Copy Message.
///
/// The tests send the key through the application, as a typed key goes, so
/// each one takes the key focus and the suite runs under `.hostedSerially`.
@Suite(.serialized, .hostedSerially) @MainActor struct AgentCopyKeyHostedTests {
  /// The key that the edit roles have, and that the menu row of Copy shows.
  static let copyChord: KeyChord = "⌘C"

  /// A thread with one message, under the key router, and a field with a
  /// selected text view in the slot below the transcript.
  struct Bed {
    /// The harness that shows the window.
    let harness: HostedViewHarness<AnyView>

    /// The command system of the window.
    let system: CommandSystem

    /// The thread model.
    let model: SessionModel

    /// The text view in the field.
    let textView: NSTextView

    /// Mounts the thread, binds the key of Copy at the scope of the thread,
    /// and sends the first message.
    ///
    /// - Parameters:
    ///   - session: The scripted session.
    ///   - system: The command system of the window.
    ///   - pasteboard: The pasteboard of Copy Message.
    init(session: ScriptedSession, system: CommandSystem, pasteboard: NSPasteboard) async throws {
      let model = session.model
      let box = TextViewBox()
      harness = HostedViewHarness(
        AnyView(
          AgentThreadView(session: model, connection: session.connection) {
            SelectedTextField(box: box).commandScope(segment: SelectedTextField.segment)
          }
          .commandKeyRouting()
          .commandSystem(system)
          .environment(\.sessionModel, model)
          .transformEnvironment(\.pasteboard) { $0 = pasteboard }
          .transaction { $0.disablesAnimations = true }),
        size: AgentCommandScopeHostedTests.windowSize)
      try await AgentCommandScopeHostedTests.sendScopeMessage(to: session, rendering: harness)
      system.registry.bindKey(
        AgentCopyKeyHostedTests.copyChord.asSequence, to: .role(.copy), mode: .cua,
        at: AgentCommandScopeHostedTests.path(of: model))
      self.system = system
      self.model = model
      textView = try #require(box.textView)
    }

    /// Gives the focus to the text view, and checks that the window holds it
    /// in the scope of the field.
    func focusTextView() throws {
      try #require(harness.window.makeFirstResponder(textView))
      harness.render()
      let focused = try #require(system.geometry.focusedPath(in: harness.window))
      try #require(focused.segments.last == SelectedTextField.segment)
    }

    /// Gives the focus to the first message of the transcript.
    func focusMessage() throws {
      let entry = try #require(model.transcript.first)
      let message = AgentCommandScopeHostedTests.path(
        of: AgentScopeKind.message(rowKey: entry.rowKey), in: model)
      try #require(system.geometry.requestFocus(at: message))
      harness.render()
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

  /// A production change that fails this test: Command-C runs the copy role
  /// of the scope while a text view of the thread holds a selection, so the
  /// selected text is not copied.
  @Test func commandCWithTextSelectedCopiesTheSelectedText() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    try await keepingPasteboards { messagePasteboard in
      let bed = try await Bed(session: session, system: CommandSystem(), pasteboard: messagePasteboard)
      defer { bed.harness.close() }
      try bed.focusTextView()

      try bed.harness.sendKey("c", modifiers: .command)

      #expect(NSPasteboard.general.string(forType: .string) == "Hello")
      #expect(messagePasteboard.string(forType: .string) == nil)
    }
  }

  /// A production change that fails this test: Command-C with the focus on a
  /// message does not run the copy role of the transcript, Copy Message.
  @Test func commandCWithAMessageFocusedRunsCopyMessage() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    try await keepingPasteboards { messagePasteboard in
      let bed = try await Bed(session: session, system: CommandSystem(), pasteboard: messagePasteboard)
      defer { bed.harness.close() }
      try bed.focusMessage()

      try bed.harness.sendKey("c", modifiers: .command)

      #expect(messagePasteboard.string(forType: .string) == AgentCommandScopeHostedTests.message)
      #expect(NSPasteboard.general.string(forType: .string) == nil)
    }
  }
}
