@testable import AgentViewKit
import EditorSwiftUI
import Testing

/// Tests of the one submit-on-commit rule of the one-line fields of the kit
/// (`EditorCommit.submittedText`): the rule that ``AgentOneLineField``, the
/// one-line ``ElicitationTextField`` and the number and date inputs of a form
/// read through `EditorSlotComposing.onFieldSubmit(_:)`.
///
/// Return (`.submit`) and Command-Return (`.submitNow`) submit the text of
/// the commit. Esc (`.cancel`) puts back the text of the focus-in, a focus
/// loss (`.focusLoss`) keeps the text, and an undo or a redo of a cancel
/// (`.restore`) writes the text into the model of the field. These three
/// submit nothing. The hosted tests of each field press the keys:
/// ``PermissionCommentFieldHostedTests`` and
/// ``ElicitationTextFieldEditingHostedTests``.
@MainActor struct OneLineFieldSubmitTests {
  /// The text of the commits of the tests.
  static let text = "Ada"

  /// The commit reasons that submit a field. It is not isolated to the main
  /// actor, because a `@Test(arguments:)` list reads it.
  nonisolated static let submittingReasons: [EditorCommitReason] = [.submit, .submitNow]

  /// The commit reasons that submit nothing. It is not isolated to the main
  /// actor, because a `@Test(arguments:)` list reads it.
  nonisolated static let keepingReasons: [EditorCommitReason] = [.cancel, .restore, .focusLoss]

  /// The text that a test types over ``text``.
  static let draft = "Ada Lovelace"

  @Test(arguments: submittingReasons)
  func returnAndCommandReturnSubmitTheTextOfTheCommit(reason: EditorCommitReason) {
    let commit = EditorCommit(reason: reason, text: Self.text, isChanged: true)

    #expect(commit.submittedText == Self.text)
  }

  @Test(arguments: keepingReasons)
  func escapeAFocusLossAndARestoreSubmitNothing(reason: EditorCommitReason) {
    let commit = EditorCommit(reason: reason, text: Self.text, isChanged: true)

    #expect(commit.submittedText == nil)
  }

  /// A Return with no change still submits: a person can press Return on an
  /// answer that the field already shows.
  @Test func aReturnWithNoChangeSubmitsTheText() {
    let commit = EditorCommit(reason: .submit, text: Self.text, isChanged: false)

    #expect(commit.submittedText == Self.text)
  }

  /// A production change that fails this test: Cancel Edit (Esc) keeps the
  /// draft, or submits it.
  @Test func cancelEditPutsBackTheFocusInTextAndSubmitsNothing() {
    let model = EditorModel(Self.text)
    let controller = SingleLineFieldController(model: model)
    var commits: [EditorCommit] = []
    controller.onCommit = { commits.append($0) }
    controller.focusDidBegin()
    model.replaceAll(Self.draft, origin: .user)

    #expect(controller.cancelEdit())

    #expect(model.text == Self.text)
    #expect(commits.map(\.reason) == [.cancel])
    #expect(commits.compactMap(\.submittedText).isEmpty)
  }

  /// A production change that fails this test: a restore, which writes the
  /// value of an undo of a cancel, answers a request.
  @Test func aRestoreWritesTheValueAndSubmitsNothing() {
    let commit = EditorCommit(reason: .restore, text: Self.draft, isChanged: true)

    #expect(commit.isChanged)
    #expect(commit.text == Self.draft)
    #expect(commit.submittedText == nil)
  }
}
