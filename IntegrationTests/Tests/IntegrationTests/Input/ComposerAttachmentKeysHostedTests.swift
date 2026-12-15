import AgentViewKitTestSupport
import AppKit
import EditorCommandsUI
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

/// Hosted tests of Paste as Attachment (Command-V, through the key router
/// of the window) and Attach Files… (no default key, run by id) in the
/// composer of a thread (cards ^hntajd7 and ^rzf0y6k).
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
  /// The window has the key router of EditorKit (`.commandKeyRouting()`),
  /// as the window of a host has. The router gives Command-V to the binding
  /// at the scope of the editor before the text view gets the key. With no
  /// router, no binding of the scope gets Command-V.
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
        .commandKeyRouting()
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

  /// Edit > Paste at the editor follows the rule of Command-V: the role walk
  /// from the editor gives Paste to Paste as Attachment of the composer
  /// while a file is on the pasteboard.
  ///
  /// A production change that fails this test: the composer binds no Paste
  /// role, or without `takesRoleFromInnerBindings`, so the row of the Edit
  /// menu pastes the file name as text.
  @Test func editPasteInTheEditorAttachesAFileOfThePasteboard() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = AttachmentChipsTestModel(attachments: [])
    let pasteboard = NSPasteboard.withUniqueName()
    pasteboard.writeObjects([Self.file as NSURL])
    let thread = try Self.mount(session, model: model, pasteboard: pasteboard)
    defer { thread.harness.close() }
    let editor = thread.path.appending(AgentScopeKind.control(EditorKitPromptEditor.identifier))

    let outcome = thread.system.registry.resolveRole(.paste, from: editor)

    #expect(outcome == .ran(handlingScope: editor))
    #expect(model.attachments.map(\.url) == [Self.file])
  }

  /// Attach Files… has no default key (D137 (b)), so the test runs it by id
  /// at the scope of the editor, as its File menu row does.
  ///
  /// A production change that fails this test: the composer mount does not
  /// give its attachment list or its file chooser to Attach Files….
  @Test func attachFilesAttachesTheChosenFiles() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let model = AttachmentChipsTestModel(attachments: [])
    let thread = try Self.mount(session, model: model, pasteboard: .withUniqueName(), chosen: [Self.file])
    defer { thread.harness.close() }
    let editor = thread.path.appending(AgentScopeKind.control(EditorKitPromptEditor.identifier))

    #expect(thread.system.registry.perform(.attachFiles, at: editor))
    #expect(model.attachments.map(\.url) == [Self.file])
  }
}
