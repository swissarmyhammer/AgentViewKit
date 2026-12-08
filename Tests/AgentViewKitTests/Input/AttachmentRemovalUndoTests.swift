import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import Foundation
import SwiftUI
import Testing

@testable import AgentViewKit

/// The attachment list and the text of a composer, and the window undo stack
/// of its window, for the tests of the undo of a removal.
@MainActor private final class AttachmentUndoFixture {
  /// The undo source of the stand-in for the typing of the editor.
  static let typingSource = UndoSourceID("tests.typing")

  /// The window undo stack.
  let stack = WindowUndoStack()

  /// The undo of the remove buttons of the attachment list.
  let undo = AttachmentRemovalUndo()

  /// The attachment list of the composer.
  var attachments: [AgentViewKit.Attachment]

  /// The text of the composer.
  var text = ""

  /// Makes the fixture with an attachment list.
  ///
  /// - Parameter attachments: The first attachment list.
  init(_ attachments: [AgentViewKit.Attachment] = AttachmentRemovalUndoTests.threeFiles) {
    self.attachments = attachments
  }

  /// The attachment list as a binding, as the composer gives it to the chips.
  var binding: Binding<[AgentViewKit.Attachment]> {
    // The stack holds the binding in its entries, and the fixture holds the
    // stack, so the binding holds the fixture weakly.
    Binding(get: { [weak self] in self?.attachments ?? [] }, set: { [weak self] in self?.attachments = $0 })
  }

  /// The identifiers of the attachments, in list order.
  var ids: [AttachmentID] {
    attachments.map(\.id)
  }

  /// Removes the attachment `id` as its remove button does.
  ///
  /// - Parameter id: The attachment to remove.
  func remove(_ id: AttachmentID) {
    undo.remove(id, from: binding, on: stack)
  }

  /// Sets the text and pushes an undo entry for the edit, as the editor of
  /// the composer does for its typing.
  ///
  /// - Parameter newText: The text after the edit.
  func type(_ newText: String) {
    let oldText = text
    text = newText
    stack.push(
      title: "Typing", source: Self.typingSource,
      undo: { [weak self] in self?.text = oldText }, redo: { [weak self] in self?.text = newText })
  }

  /// Runs one undo of the window and waits until its work ran.
  func undoLast() async {
    stack.undo()
    await stack.waitUntilIdle()
  }

  /// Runs one redo of the window and waits until its work ran.
  func redoLast() async {
    stack.redo()
    await stack.waitUntilIdle()
  }

  /// Sends a prompt from the composer, as a Return press does.
  ///
  /// - Parameter prompt: The text of the prompt. The default is a plain text
  ///   that links to no file.
  /// - Returns: The outcome of the submit.
  @discardableResult
  func send(_ prompt: AttributedString = AttributedString("prompt")) -> PromptSubmitOutcome {
    var sentText = prompt
    return PromptInputView<EditorKitPromptEditor, DefaultPromptAccessory>.apply(
      .send, text: Binding(get: { sentText }, set: { sentText = $0 }), attachments: binding,
      removalUndo: undo, onSubmit: {}, start: { _ in })
  }

  /// The undo source of the entries of a file.
  ///
  /// - Parameter file: The attachment of the file.
  /// - Returns: The source.
  func source(of file: AgentViewKit.Attachment) -> UndoSourceID {
    undo.source(for: file.url)
  }
}

/// Tests for the undo and the redo of the removal of an attachment from the
/// composer, on the window undo stack (the decision of the user,
/// 2026-12-07).
@Suite @MainActor struct AttachmentRemovalUndoTests {
  /// Three files in the attachment list. The files do not have to exist.
  static let threeFiles = ["a.swift", "b.pdf", "c.txt"].map {
    AgentViewKit.Attachment(url: URL(filePath: "/tmp/attachment-undo/\($0)"))
  }

  /// The identifiers of ``threeFiles``.
  static let ids = threeFiles.map(\.id)

  // MARK: - Remove

  /// A production change that fails this test: the remove button keeps the
  /// attachment in the list.
  @Test func aRemoveTakesTheAttachmentOutOfTheList() {
    let fixture = AttachmentUndoFixture()

    fixture.remove(Self.ids[1])

    #expect(fixture.ids == [Self.ids[0], Self.ids[2]])
  }

  /// A production change that fails this test: a remove pushes no entry, so
  /// the Edit menu shows no "Undo Remove Attachment".
  @Test func aRemovePushesAnEntryWithTheRemoveAttachmentTitle() {
    let fixture = AttachmentUndoFixture()

    fixture.remove(Self.ids[1])

    #expect(fixture.stack.undoTitle == AttachmentRemovalUndo.title)
  }

  /// A production change that fails this test: a remove pushes two entries,
  /// so one ⌘Z does not undo the whole remove.
  @Test func aRemovePushesOnlyOneEntry() async throws {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    try #require(fixture.stack.canUndo)

    await fixture.undoLast()

    #expect(!fixture.stack.canUndo)
  }

  /// A production change that fails this test: a remove with no window undo
  /// stack keeps the attachment.
  @Test func aRemoveWithNoStackTakesTheAttachmentOut() {
    let fixture = AttachmentUndoFixture()

    fixture.undo.remove(Self.ids[1], from: fixture.binding, on: nil)

    #expect(fixture.ids == [Self.ids[0], Self.ids[2]])
  }

  /// A production change that fails this test: a remove of an attachment
  /// that the list does not hold pushes an entry that does nothing.
  @Test func aRemoveOfAnAttachmentThatIsNotInTheListPushesNoEntry() {
    let fixture = AttachmentUndoFixture([Self.threeFiles[0]])

    fixture.remove(Self.ids[1])

    #expect(!fixture.stack.canUndo)
  }

  // MARK: - Undo and redo

  /// A production change that fails this test: the undo of a remove puts
  /// the attachment at the end of the list, or does not put it back.
  @Test func anUndoPutsTheAttachmentBackAtItsOldPosition() async throws {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    try #require(fixture.ids == [Self.ids[0], Self.ids[2]])

    await fixture.undoLast()

    #expect(fixture.ids == Self.ids)
  }

  /// A production change that fails this test: the redo of an undone remove
  /// does not take the attachment out again.
  @Test func aRedoTakesTheAttachmentOutAgain() async {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    await fixture.undoLast()

    await fixture.redoLast()

    #expect(fixture.ids == [Self.ids[0], Self.ids[2]])
  }

  /// A production change that fails this test: two undos of two removes put
  /// the attachments back in the wrong places.
  @Test func twoUndosPutTwoRemovedAttachmentsBackAtTheirOldPositions() async throws {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[0])
    fixture.remove(Self.ids[2])
    try #require(fixture.ids == [Self.ids[1]])

    await fixture.undoLast()
    await fixture.undoLast()

    #expect(fixture.ids == Self.ids)
  }

  /// A production change that fails this test: an undo puts an attachment
  /// back after the list got shorter by a change that is not on the stack,
  /// at a place past the end of the list.
  @Test func anUndoPutsTheAttachmentAtTheEndWhenItsOldPositionIsPastTheEnd() async throws {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[2])
    fixture.attachments.removeAll { $0.id == Self.ids[1] }
    try #require(fixture.ids == [Self.ids[0]])

    await fixture.undoLast()

    #expect(fixture.ids == [Self.ids[0], Self.ids[2]])
  }

  /// A production change that fails this test: an undo puts an attachment
  /// back that the list already holds again, so the list holds it two times.
  @Test func anUndoDoesNotAddASecondCopyOfAnAttachmentThatIsBack() async throws {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    try #require(fixture.stack.canUndo)
    fixture.attachments.append(Self.threeFiles[1])

    await fixture.undoLast()

    #expect(fixture.ids == [Self.ids[0], Self.ids[2], Self.ids[1]])
  }

  /// A production change that fails this test: an undo that cannot put its
  /// attachment back keeps its entry, so ⌘Z stops at it again.
  @Test func anUndoThatCannotApplyTakesItsEntryOffTheStack() async throws {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    try #require(fixture.stack.canUndo)
    fixture.attachments.append(Self.threeFiles[1])

    await fixture.undoLast()

    #expect(!fixture.stack.canUndo && !fixture.stack.canRedo)
  }

  /// A production change that fails this test: a redo that cannot take its
  /// attachment out keeps its entry, so ⇧⌘Z stops at it again.
  @Test func aRedoThatCannotApplyTakesItsEntryOffTheStack() async throws {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    await fixture.undoLast()
    try #require(fixture.stack.canRedo)
    fixture.attachments.removeAll { $0.id == Self.ids[1] }

    await fixture.redoLast()

    #expect(!fixture.stack.canUndo && !fixture.stack.canRedo)
  }

  // MARK: - Refusal

  /// A production change that fails this test: a disabled composer lets ⌘Z
  /// change its attachment list.
  @Test func aRefusingListOffersNoUndo() {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])

    fixture.undo.isRefusing = true

    #expect(!fixture.stack.canUndo)
  }

  /// A production change that fails this test: an undo of a refusing list
  /// changes the list.
  @Test func anUndoOfARefusingListKeepsTheList() async throws {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    try #require(fixture.stack.canUndo)
    fixture.undo.isRefusing = true

    await fixture.undoLast()

    #expect(fixture.ids == [Self.ids[0], Self.ids[2]])
  }

  /// A production change that fails this test: an entry stays refused after
  /// the composer is enabled again.
  @Test func aListThatStopsRefusingOffersTheUndoAgain() {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    fixture.undo.isRefusing = true

    fixture.undo.isRefusing = false

    #expect(fixture.stack.canUndo)
  }

  // MARK: - Lifetime

  /// A production change that fails this test: the entries of a composer
  /// that went away stay on the stack, so ⌘Z writes into a list that is gone.
  @Test func aReleasedUndoTakesItsEntriesOffTheStack() async throws {
    let fixture = AttachmentUndoFixture()
    var released: AttachmentRemovalUndo? = AttachmentRemovalUndo()
    released?.remove(Self.ids[1], from: fixture.binding, on: fixture.stack)
    try #require(fixture.stack.canUndo)

    released = nil
    await ObservationWait.until { !fixture.stack.canUndo }

    #expect(!fixture.stack.canUndo)
  }

  /// A production change that fails this test: a composer that goes away
  /// takes the entries of other sources off the stack.
  @Test func aReleasedUndoKeepsTheEntriesOfTheText() async throws {
    let fixture = AttachmentUndoFixture()
    fixture.type("Hello")
    var released: AttachmentRemovalUndo? = AttachmentRemovalUndo()
    released?.remove(Self.ids[1], from: fixture.binding, on: fixture.stack)
    try #require(fixture.stack.undoTitle == AttachmentRemovalUndo.title)

    released = nil
    await ObservationWait.until { fixture.stack.undoTitle != AttachmentRemovalUndo.title }

    #expect(fixture.stack.undoTop?.source == AttachmentUndoFixture.typingSource)
  }

  // MARK: - One history with the text

  /// A production change that fails this test: the removes and the text
  /// edits are on two histories, so an undo does not revert the newest of
  /// them first.
  @Test func undoRevertsTextEditsAndRemovesInTheReverseOrderOfTheirChanges() async {
    let fixture = AttachmentUndoFixture()
    fixture.type("Hello")
    fixture.remove(Self.ids[1])
    fixture.type("Hello there")
    var states: [String] = []

    for _ in 0..<3 {
      await fixture.undoLast()
      states.append("\(fixture.text)|\(fixture.ids.count)")
    }

    #expect(states == ["Hello|2", "Hello|3", "|3"])
  }

  /// A production change that fails this test: the redo of the removes and
  /// the text edits does not follow the order of their changes.
  @Test func redoReappliesTextEditsAndRemovesInTheOrderOfTheirChanges() async {
    let fixture = AttachmentUndoFixture()
    fixture.type("Hello")
    fixture.remove(Self.ids[1])
    fixture.type("Hello there")
    for _ in 0..<3 { await fixture.undoLast() }
    var states: [String] = []

    for _ in 0..<3 {
      await fixture.redoLast()
      states.append("\(fixture.text)|\(fixture.ids.count)")
    }

    #expect(states == ["Hello|3", "Hello|2", "Hello there|2"])
  }

  // MARK: - Send

  /// A production change that fails this test: after a send, an undo puts
  /// back an attachment that the prompt sent. The person removed the file,
  /// attached it again, and sent it.
  @Test func anUndoAfterASendDoesNotPutBackASentAttachment() async throws {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    try #require(fixture.stack.canUndo)
    fixture.attachments.append(Self.threeFiles[1])
    fixture.send()

    await fixture.undoLast()

    #expect(fixture.attachments.isEmpty)
  }

  /// A production change that fails this test: after a send, a redo removes
  /// an attachment again that the prompt sent, so the redo does nothing.
  @Test func aSendTakesTheRedoOfASentAttachmentOffTheStack() async throws {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    await fixture.undoLast()
    try #require(fixture.stack.canRedo)

    fixture.send()

    #expect(!fixture.stack.canRedo)
  }

  /// A production change that fails this test: a send takes the entry of
  /// an attachment off the stack that the prompt did not send.
  @Test func anUndoAfterASendPutsBackAnAttachmentThatWasNotSent() async {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    fixture.send()

    await fixture.undoLast()

    #expect(fixture.ids == [Self.ids[1]])
  }

  /// A production change that fails this test: after a send, an undo puts
  /// back the chip of a file that the prompt sent through a link of its
  /// text.
  @Test func anUndoAfterASendDoesNotPutBackAFileThatTheTextSent() throws {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    try #require(fixture.stack.canUndo)
    var prompt = AttributedString("see this")
    prompt.link = Self.threeFiles[1].url

    fixture.send(prompt)

    #expect(!fixture.stack.canUndo)
  }

  /// A production change that fails this test: a send that the text stops
  /// takes the entries of the attachments off the stack.
  @Test func aBlankSendKeepsTheEntryOfARemove() {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])

    let outcome = PromptInputView<EditorKitPromptEditor, DefaultPromptAccessory>.apply(
      .send, text: .constant(AttributedString("  ")), attachments: fixture.binding,
      removalUndo: fixture.undo, onSubmit: {}, start: { _ in })

    #expect(outcome == .notSent && fixture.stack.canUndo)
  }

  // MARK: - Forget

  /// A production change that fails this test: an attachment that a drop or
  /// a paste adds again keeps the entry of its remove, so ⌘Z stops at an
  /// undo that changes nothing.
  @Test func forgettingAFileTakesTheEntryOfItsRemoveOffTheStack() throws {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    try #require(fixture.stack.canUndo)

    fixture.undo.forget([Self.threeFiles[1].url])

    #expect(!fixture.stack.canUndo)
  }

  /// A production change that fails this test: forgetting one attachment
  /// takes the entries of other sources off the stack.
  @Test func forgettingAFileKeepsTheEntriesOfOtherFiles() {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[0])
    fixture.remove(Self.ids[1])

    fixture.undo.forget([Self.threeFiles[1].url])

    #expect(fixture.stack.undoTop?.source == fixture.source(of: Self.threeFiles[0]))
  }

  /// A production change that fails this test: forgetting a file takes the
  /// entries of the typing off the stack.
  @Test func forgettingAFileKeepsTheEntriesOfTheText() throws {
    let fixture = AttachmentUndoFixture()
    fixture.type("Hello")
    fixture.remove(Self.ids[1])
    try #require(fixture.stack.undoTop?.source == fixture.source(of: Self.threeFiles[1]))

    fixture.undo.forget([Self.threeFiles[1].url])

    #expect(fixture.stack.undoTop?.source == AttachmentUndoFixture.typingSource)
  }

  /// A production change that fails this test: a send in one composer takes
  /// the entries of another composer in the same window off the stack.
  @Test func forgettingAFileKeepsTheEntriesOfTheSameFileInAnotherList() throws {
    let fixture = AttachmentUndoFixture()
    var otherList = Self.threeFiles
    let otherUndo = AttachmentRemovalUndo()
    otherUndo.remove(
      Self.ids[1], from: Binding(get: { otherList }, set: { otherList = $0 }), on: fixture.stack)
    try #require(fixture.stack.canUndo)

    fixture.undo.forget([Self.threeFiles[1].url])

    #expect(fixture.stack.undoTop?.source == otherUndo.source(for: Self.threeFiles[1].url))
  }

  // MARK: - Drop

  /// A production change that fails this test: a drop of a removed file
  /// keeps the entry of its remove, so ⌘Z stops at an undo that cannot
  /// apply.
  @Test func aDropOfARemovedFileTakesTheEntryOfItsRemoveOffTheStack() throws {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    try #require(fixture.stack.canUndo)

    fixture.undo.add([.file(Self.threeFiles[1].url)], to: &fixture.attachments)

    #expect(!fixture.stack.canUndo)
  }

  /// A production change that fails this test: a drop of a new file takes
  /// the entries of the files that the list held before off the stack.
  @Test func aDropOfANewFileKeepsTheEntriesOfTheFilesInTheList() async throws {
    let fixture = AttachmentUndoFixture()
    fixture.remove(Self.ids[1])
    await fixture.undoLast()
    try #require(fixture.stack.canRedo)

    fixture.undo.add([.file(URL(filePath: "/tmp/attachment-undo/d.md"))], to: &fixture.attachments)

    #expect(fixture.stack.canRedo)
  }
}
