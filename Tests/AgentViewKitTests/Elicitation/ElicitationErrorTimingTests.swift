import EditorSwiftUI
import Testing

@testable import AgentViewKit

/// Tests of when a field of an elicitation form shows its errors: a field of
/// typed text when the person leaves it, and a checkbox or a choice at each
/// change of its answer.
@Suite struct ElicitationErrorTimingTests {
  /// A production change that fails this test: a text field shows its errors
  /// at each change, so a typed answer shows an error at its first
  /// character.
  @Test(arguments: [
    ElicitationFieldSchema.Kind.text(minLength: nil, maxLength: nil, pattern: nil, format: nil),
    .number(integer: true, minimum: nil, maximum: nil),
    .date(dateTime: false),
  ])
  func aFieldOfTypedTextWaitsForTheLeave(kind: ElicitationFieldSchema.Kind) {
    #expect(!ElicitationView.showsErrorsAtEachChange(kind))
  }

  /// A production change that fails this test: a checkbox or a choice waits
  /// for a leave that a click never gives.
  @Test(arguments: [
    ElicitationFieldSchema.Kind.boolean,
    .singleChoice([]),
    .multiChoice([], minItems: nil, maxItems: nil),
  ])
  func aCheckboxOrAChoiceShowsItsErrorsAtEachChange(kind: ElicitationFieldSchema.Kind) {
    #expect(ElicitationView.showsErrorsAtEachChange(kind))
  }

  /// A production change that fails this test: a focus loss, Return or
  /// Command-Return does not end the edit of a field.
  @Test(arguments: [EditorCommitReason.submit, .submitNow, .focusLoss])
  func aCommitOrAFocusLossLeavesTheField(reason: EditorCommitReason) {
    #expect(reason.leavesElicitationField)
  }

  /// A production change that fails this test: Esc, which puts back the text
  /// of the focus-in, or an undo of a cancel shows the errors of the field.
  @Test(arguments: [EditorCommitReason.cancel, .restore])
  func aCancelOrARestoreDoesNotLeaveTheField(reason: EditorCommitReason) {
    #expect(!reason.leavesElicitationField)
  }
}
