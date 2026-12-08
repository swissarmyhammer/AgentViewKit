import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import SwiftUI
import Testing

@testable import AgentViewKit

/// The attachment of the kit. Swift Testing declares a type with the same
/// name.
private typealias Attachment = AgentViewKit.Attachment

/// A thread view of a scripted session with a composer that shows the
/// attachments of its model.
///
/// The thread view applies the agent command scope of the session at the root
/// of the window, so EditorKit gives the window its undo stack there.
struct AttachmentUndoThreadHost: View {
  /// The scripted session of the thread.
  let session: ScriptedSession

  /// The text and the attachments of the composer.
  @Bindable var composer: PromptInputHostedTestModel

  var body: some View {
    AgentThreadView(session: session.model, connection: session.connection) {
      PromptInputView(text: $composer.text, attachments: $composer.attachments) {
        composer.submitCount += 1
      }
    }
  }
}

/// Tests for the undo of the remove button of an attachment chip, on the
/// window undo stack that the typing of the composer is on (the decision of
/// the user, 2026-12-07).
///
/// The harness cannot send a ⌘Z or a ⇧⌘Z through `NSApplication`, so the
/// tests run `edit.undo` and `edit.redo` through the command registry of the
/// window: the commands that ⌘Z and ⇧⌘Z resolve to.
@Suite(.serialized, .hostedSerially) @MainActor struct AttachmentRemovalUndoHostedTests {
  /// The prompt that the tests type.
  static let message = "Hello"

  /// Two files in the attachment list. The files do not have to exist.
  private static let twoFiles = ["Main.swift", "Report.pdf"].map {
    Attachment(url: URL(filePath: "/tmp/attachment-removal-undo/\($0)"))
  }

  /// The identifiers of ``twoFiles``.
  static let ids = twoFiles.map(\.id)

  /// Shows the thread of `session` with its composer, under a command
  /// system, and renders it.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - composer: The text and the attachments of the composer.
  /// - Returns: The mounted thread.
  /// - Throws: An error when the window has no undo stack.
  static func mount(
    _ session: ScriptedSession, composer: PromptInputHostedTestModel
  ) throws -> MountedThread<some View> {
    try ComposerHarness.mountThread(of: session.model) {
      AttachmentUndoThreadHost(session: session, composer: composer)
        .environment(\.sessionModel, session.model)
    }
  }

  /// Presses the remove button of the chip of `id`.
  ///
  /// - Parameters:
  ///   - id: The attachment to remove.
  ///   - thread: The mounted thread.
  /// - Throws: An error when the window shows no remove button of `id`.
  static func pressRemove(of id: AttachmentID, in thread: MountedThread<some View>) throws {
    try thread.harness.perform(.press, on: AttachmentChips.removeIdentifier(for: id))
    thread.harness.render()
  }

  /// Runs `edit.undo` until the remove entry is the undo top of the window,
  /// so the stack reverts each typing entry above it.
  ///
  /// Each run must change the text of the composer. Thus the loop ends at the
  /// remove entry, or stops the test at the first undo that is not typing.
  ///
  /// - Parameters:
  ///   - thread: The mounted thread.
  ///   - composer: The text and the attachments of the composer.
  /// - Throws: An error when `edit.undo` is not available, or when an undo
  ///   above the remove entry does not change the text.
  static func undoTyping(in thread: MountedThread<some View>, composer: PromptInputHostedTestModel)
    async throws
  {
    while thread.stack.undoTitle != AttachmentRemovalUndo.title {
      try #require(thread.stack.canUndo)
      let textBefore = composer.plainText
      try await ComposerWindowUndoHostedTests.perform(.undo, in: thread)
      try #require(composer.plainText != textBefore)
    }
  }

  /// A remove after typing is the window undo top, and one `edit.undo` puts
  /// the attachment back at its old position with the typed text kept.
  @Test func oneUndoAfterTypingAndARemovePutsTheAttachmentBackAndKeepsTheText() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let composer = PromptInputHostedTestModel(attachments: Self.twoFiles)
    let thread = try Self.mount(session, composer: composer)
    defer { thread.harness.close() }
    try await ComposerWindowUndoHostedTests.typeMessage(in: thread, composer: composer)
    try Self.pressRemove(of: Self.ids[0], in: thread)
    try #require(composer.attachments.map(\.id) == [Self.ids[1]])
    try #require(thread.stack.undoTitle == AttachmentRemovalUndo.title)

    try await ComposerWindowUndoHostedTests.perform(.undo, in: thread)

    #expect(composer.attachments.map(\.id) == Self.ids)
    #expect(composer.plainText == Self.message)
    #expect(thread.harness.element(identifier: AttachmentChips.chipIdentifier(for: Self.ids[0])) != nil)
  }

  /// `edit.redo`, the command of ⇧⌘Z, takes the attachment out again after
  /// the undo.
  @Test func theRedoTakesTheAttachmentOutAgain() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let composer = PromptInputHostedTestModel(attachments: Self.twoFiles)
    let thread = try Self.mount(session, composer: composer)
    defer { thread.harness.close() }
    try Self.pressRemove(of: Self.ids[0], in: thread)
    try await ComposerWindowUndoHostedTests.perform(.undo, in: thread)
    try #require(composer.attachments.map(\.id) == Self.ids)

    try await ComposerWindowUndoHostedTests.perform(.redo, in: thread)

    #expect(composer.attachments.map(\.id) == [Self.ids[1]])
    #expect(thread.stack.undoTitle == AttachmentRemovalUndo.title)
  }

  /// Typing after a remove is newer than the remove, so `edit.undo` takes
  /// the typing out first and keeps the attachment out. The next
  /// `edit.undo` then puts the attachment back: one history, in order.
  @Test func theUndoRevertsTypingAfterARemoveBeforeTheRemove() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let composer = PromptInputHostedTestModel(attachments: Self.twoFiles)
    let thread = try Self.mount(session, composer: composer)
    defer { thread.harness.close() }
    try Self.pressRemove(of: Self.ids[0], in: thread)
    try await ComposerWindowUndoHostedTests.typeMessage(in: thread, composer: composer)

    try await Self.undoTyping(in: thread, composer: composer)
    try #require(composer.plainText.isEmpty)
    #expect(composer.attachments.map(\.id) == [Self.ids[1]])

    try await ComposerWindowUndoHostedTests.perform(.undo, in: thread)

    #expect(composer.attachments.map(\.id) == Self.ids)
  }
}
