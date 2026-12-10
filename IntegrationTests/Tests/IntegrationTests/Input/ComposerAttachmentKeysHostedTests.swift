import AgentViewKitTestSupport
import AppKit
import EditorTestSupport
import Foundation
import SwiftUI
import Testing

@testable import AgentViewKit

/// A thread whose composer keeps its text and its attachments in a model.
private struct AttachmentThreadHost: View {
  /// The scripted session of the thread.
  let session: ScriptedSession

  /// The text and the attachments of the composer.
  @Bindable var model: AttachmentChipsTestModel

  var body: some View {
    AgentThreadView(session: session.model, connection: session.connection) {
      PromptInputView(text: $model.text, attachments: $model.attachments, onSubmit: {})
    }
  }
}

/// Hosted tests of the keys of Paste as Attachment (Command-V) and Attach
/// Files… (Shift-Command-A) in the editor of the composer of a thread,
/// through the key router of the window (cards ^hntajd7 and ^rzf0y6k).
///
/// Each test gives the composer a pasteboard of its own and a file chooser
/// that returns fixed files, so that no test reads the general pasteboard
/// or shows an open panel.
@Suite(.serialized, .hostedSerially) @MainActor struct ComposerAttachmentKeysHostedTests {
  /// A file that the tests attach. The file does not have to exist.
  static let file = URL(filePath: "/tmp/ComposerAttachmentKeysHostedTests/notes.txt")

  /// Mounts a thread of `session` with the composer of `model`, and focuses
  /// the editor of the composer.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - model: The text and the attachments of the composer.
  ///   - pasteboard: The pasteboard of the composer.
  ///   - chosen: The files that the file chooser of Attach Files… gives.
  /// - Returns: The mounted thread.
  /// - Throws: An error when the editor does not get the focus.
  static func mount(
    _ session: ScriptedSession, model: AttachmentChipsTestModel, pasteboard: NSPasteboard, chosen: [URL] = []
  ) throws -> MountedThread<some View> {
    let thread = try ComposerHarness.mountThread(of: session.model) {
      AttachmentThreadHost(session: session, model: model)
        .environment(\.sessionModel, session.model)
        .environment(\.pasteboard, pasteboard)
        .environment(\.composerFileChooser, ComposerFileChooser { chosen })
    }
    try #require(thread.harness.focusFirstEditableTextView())
    return thread
  }

  /// A production change that fails this test: Command-V in the editor
  /// pastes only images, or does not reach Paste as Attachment.
  @Test func commandVInTheEditorAttachesAFileOfThePasteboard() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = AttachmentChipsTestModel(attachments: [])
    let pasteboard = NSPasteboard.withUniqueName()
    pasteboard.writeObjects([Self.file as NSURL])
    let thread = try Self.mount(session, model: model, pasteboard: pasteboard)
    defer { thread.harness.close() }

    try thread.harness.sendKey("v", modifiers: .command)

    #expect(model.attachments.map(\.url) == [Self.file])
  }

  /// A production change that fails this test: Shift-Command-A in the
  /// editor runs no Attach Files….
  @Test func shiftCommandAInTheEditorAttachesTheChosenFiles() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = AttachmentChipsTestModel(attachments: [])
    let thread = try Self.mount(session, model: model, pasteboard: .withUniqueName(), chosen: [Self.file])
    defer { thread.harness.close() }

    try thread.harness.sendKey("a", modifiers: [.command, .shift])

    #expect(model.attachments.map(\.url) == [Self.file])
  }
}
