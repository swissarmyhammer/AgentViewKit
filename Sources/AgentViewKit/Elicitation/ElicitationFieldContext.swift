import EditorSwiftUI
import FoundationModelsACP
import SwiftUI

/// The data that the kit gives to each elicitation field view
/// (plan.md §13.2).
///
/// A default field view and an override get the same context. The view reads
/// ``schema``, shows the answer of ``value``, writes a new answer to
/// ``value``, and shows the errors of ``validation``. A view whose control
/// takes typed text calls ``endEdit`` when the person leaves the field.
public struct ElicitationFieldContext {
  /// The field schema: the title, the description, the constraints, the
  /// format, and the choices.
  public let schema: ElicitationFieldSchema

  /// The current answer of the field. `nil` means that there is no answer.
  public let value: Binding<JSONValue?>

  /// The validation state that the field shows.
  ///
  /// ``ElicitationView`` gives ``FieldValidationState/satisfied`` until the
  /// person leaves a field that takes typed text (``endEdit``), changes the
  /// answer of another field, or tries to submit the form, so a new form
  /// shows no error, and a typed answer shows no error at its first
  /// character. After that, it gives the state of the current answer.
  public let validation: FieldValidationState

  /// Tells the form that the person left the field, or ended its edit with
  /// a commit, such as Return. ``ElicitationView`` then shows the errors of
  /// the field (HIG Text fields: "when entering an email address, it’s best
  /// to validate when people switch to another field"). A view whose control
  /// takes typed text (a text, a number or a date field) calls it; the
  /// default views call it for each commit that ends the edit
  /// (``endsEdit(on:)``).
  public let endEdit: @MainActor () -> Void

  /// `true` when the answer is sensitive, such as a secret: the agent marks
  /// the request with `"sensitive": true` in its `_meta`
  /// (``FoundationModelsACPClient/PendingElicitation/isSensitive``).
  ///
  /// A field view must not show the answer on the screen, log the answer,
  /// keep it after the form closes, put it in undo history, or put it on the
  /// pasteboard. ``ElicitationTextField`` edits an EditorKit model with the
  /// `secret` secrecy for a sensitive answer
  /// (``ElicitationTextField/secrecy(of:)``): the field shows a bullet for
  /// each character, keeps no undo or cancel entry, and copies nothing.
  public let isSensitive: Bool

  /// Makes a context.
  ///
  /// - Parameters:
  ///   - schema: The field schema.
  ///   - value: The binding to the answer of the field.
  ///   - validation: The validation state of the answer.
  ///   - isSensitive: `true` when the answer is sensitive.
  ///   - endEdit: Tells the form that the person left the field.
  public init(
    schema: ElicitationFieldSchema,
    value: Binding<JSONValue?>,
    validation: FieldValidationState,
    isSensitive: Bool = false,
    endEdit: @escaping @MainActor () -> Void = {}
  ) {
    self.schema = schema
    self.value = value
    self.validation = validation
    self.isSensitive = isSensitive
    self.endEdit = endEdit
  }

  /// Calls ``endEdit`` when `commit` ends the edit of an input of the field:
  /// a focus loss, Commit Edit (Return) or Submit Now (Command-Return). A
  /// cancel puts back the text of the focus-in, and a restore ends no edit,
  /// so neither calls it.
  ///
  /// - Parameter commit: One end of an edit of the input.
  @MainActor public func endsEdit(on commit: EditorCommit) {
    guard commit.reason.leavesElicitationField else { return }
    endEdit()
  }

  /// Makes a context that validates the current answer with
  /// ``ElicitationValidator/validate(_:against:)``.
  ///
  /// - Parameters:
  ///   - schema: The field schema.
  ///   - value: The binding to the answer of the field.
  public init(schema: ElicitationFieldSchema, value: Binding<JSONValue?>) {
    self.init(
      schema: schema,
      value: value,
      validation: ElicitationValidator.validate(value.wrappedValue, against: schema)
    )
  }

  /// The accessibility identifier of the field.
  ///
  /// This is `elicitation-field-<name>`. See
  /// ``ElicitationFieldView/identifier(for:)``.
  public var identifier: String {
    ElicitationFieldView.identifier(for: schema.name)
  }

  /// The accessibility identifier of the main control of the field.
  ///
  /// This is `elicitation-field-<name>-control`.
  public var controlIdentifier: String {
    ElicitationFieldView.controlIdentifier(for: schema.name)
  }
}

extension EditorCommitReason {
  /// Whether this end of an edit of an input of an elicitation field shows
  /// the errors of the field: a focus loss, Commit Edit or Submit Now.
  var leavesElicitationField: Bool {
    switch self {
    case .submit, .submitNow, .focusLoss: true
    case .cancel, .restore: false
    }
  }
}
