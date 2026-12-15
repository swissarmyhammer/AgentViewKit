import AgentViewKitTestSupport
import AppKit
import EditorTestSupport
import FoundationModelsACP
import SwiftUI
import Testing

@testable import AgentViewKit

/// The controls of the default field views of a form: each one is an
/// EditorKit field control, which takes its look from the theme
/// (Docs/decisions/focus-audit.md, "Raw controls").
///
/// Each test lays out the field in a window that is never ordered in
/// (``ControlProbe``), and reads the accessibility element of the control.
@MainActor @Suite struct ElicitationFieldControlTests {
  /// The property name of the field of each test.
  static let name = "field"

  /// The values of the choices of a menu: more than the largest count of a
  /// radio group, so the field shows a menu.
  static let menuChoiceValues = ["c1", "c2", "c3", "c4", "c5", "c6"]

  /// The accessibility identifier of the control of the field.
  static var controlIdentifier: String { ElicitationFieldView.controlIdentifier(for: name) }

  /// A field context of `kind` that reads and writes `box`.
  ///
  /// - Parameters:
  ///   - kind: The kind of the field.
  ///   - box: The answer of the field.
  /// - Returns: The context.
  static func context(_ kind: ElicitationFieldSchema.Kind, box: AnswerBox = AnswerBox()) -> ElicitationFieldContext {
    ElicitationFieldContext(schema: ElicitationTestFields.field(kind, name: name), value: box.binding)
  }

  /// The maximum of the number fields of the stepper tests.
  static let maximum = 9.0

  /// The steps above ``maximum`` of the typed number of
  /// ``aStepDownFromANumberAboveTheMaximumGoesToTheMaximum()``.
  static let stepsAboveTheMaximum = 5.0

  /// A number field with a maximum and no minimum: the field shows a
  /// stepper.
  ///
  /// - Parameter box: The answer of the field.
  /// - Returns: The field.
  static func stepperField(box: AnswerBox = AnswerBox()) -> ElicitationNumberField {
    ElicitationNumberField(context: context(.number(integer: true, minimum: nil, maximum: maximum), box: box))
  }

  /// The identifier of the up button of the EditorKit `StepperField` of the
  /// field.
  static var increaseIdentifier: String { controlIdentifier + ".increase" }

  /// The identifier of the down button of the EditorKit `StepperField` of
  /// the field.
  static var decreaseIdentifier: String { controlIdentifier + ".decrease" }

  /// A production change that fails this test: the number field shows a
  /// system `Stepper` in place of the EditorKit `StepperField`, which has an
  /// up and a down button.
  @Test func theNumberFieldWithNoRangeShowsTheUpButtonOfAStepperField() async {
    let role = await ControlProbe.read(Self.increaseIdentifier, in: Self.stepperField(), accessibilityRole(of:))

    #expect(role == NSAccessibility.Role.button.rawValue)
  }

  /// A production change that fails this test: the stepper of the number
  /// field draws its chevrons in a font that is not the `ui` face of the
  /// theme.
  @Test func theStepperOfTheNumberFieldTakesTheUIFaceOfTheTheme() async throws {
    let frames = try #require(
      await ControlProbe.frames(of: Self.increaseIdentifier, in: Self.stepperField(), enlarging: .ui))

    #expect(frames.themed.width > frames.plain.width)
  }

  /// A production change that fails this test: the stepper clamps a number
  /// above the maximum before it steps (`typedValues: .clamp`), so a step
  /// down goes one below the maximum. With `typedValues: .keep`, a typed
  /// number above the maximum stays, the validator shows its error, and a
  /// step down goes to the maximum.
  @Test func aStepDownFromANumberAboveTheMaximumGoesToTheMaximum() async {
    let box = AnswerBox(.number(Self.maximum + Self.stepsAboveTheMaximum))

    _ = await ControlProbe.read(Self.decreaseIdentifier, in: Self.stepperField(box: box)) {
      try? performAccessibilityPress(on: $0)
    }

    #expect(box.value == .number(Self.maximum))
  }

  /// A number field with a minimum and a maximum.
  ///
  /// - Parameter box: The answer of the field.
  /// - Returns: The field.
  static func boundedField(box: AnswerBox = AnswerBox()) -> ElicitationNumberField {
    ElicitationNumberField(context: context(.number(integer: true, minimum: minimum, maximum: maximum), box: box))
  }

  /// The minimum of the number field of ``boundedField(box:)``.
  static let minimum = 1.0

  /// A production change that fails this test: a number field with a
  /// minimum and a maximum shows a slider in place of the EditorKit
  /// `StepperField`, so the exact number cannot be typed (HIG Steppers).
  @Test func theNumberFieldWithARangeShowsAStepperField() async {
    let role = await ControlProbe.read(Self.increaseIdentifier, in: Self.boundedField(), accessibilityRole(of:))

    #expect(role == NSAccessibility.Role.button.rawValue)
  }

  /// A production change that fails this test: the up button of a number
  /// field with a range and no answer steps from a shown number, such as
  /// the minimum, and not from no answer to the minimum, or writes no answer.
  @Test func aStepUpOfABoundedFieldWithNoAnswerGoesToTheMinimum() async {
    let box = AnswerBox()

    _ = await ControlProbe.read(Self.increaseIdentifier, in: Self.boundedField(box: box)) {
      try? performAccessibilityPress(on: $0)
    }

    #expect(box.value == .number(Self.minimum))
  }

  /// A production change that fails this test: the number field gives the
  /// stepper no start for a step from no answer, so a step up in a field
  /// with no minimum goes to the lower end of the open range, a number near
  /// -9007199254740991, and not to 0.
  @Test func aStepUpOfAFieldWithNoMinimumAndNoAnswerGoesToZero() async {
    let box = AnswerBox()

    _ = await ControlProbe.read(Self.increaseIdentifier, in: Self.stepperField(box: box)) {
      try? performAccessibilityPress(on: $0)
    }

    #expect(box.value == .number(0))
  }

  /// A production change that fails this test: a step down from no answer
  /// in a field with no minimum goes to the lower end of the open range and
  /// not to 0.
  @Test func aStepDownOfAFieldWithNoMinimumAndNoAnswerGoesToZero() async {
    let box = AnswerBox()

    _ = await ControlProbe.read(Self.decreaseIdentifier, in: Self.stepperField(box: box)) {
      try? performAccessibilityPress(on: $0)
    }

    #expect(box.value == .number(0))
  }

  /// The text of the number input of a field with no answer: empty, so the
  /// text that the input shows is no number, and a typed number is an
  /// answer.
  static let noAnswerText = ""

  /// A production change that fails this test: the number field binds a
  /// number that is not optional, so with no answer the input shows the
  /// minimum, and a typed minimum is no change of the text and no answer.
  @Test func theNumberInputOfABoundedFieldWithNoAnswerIsEmpty() async {
    let text = await ControlProbe.read(Self.controlIdentifier, in: Self.boundedField(), accessibilityValue(of:))

    #expect(text == Self.noAnswerText)
  }

  /// A production change that fails this test: the number field binds a
  /// number that is not optional, so with no answer and no minimum the input
  /// shows 0, and a typed 0 is no change of the text and no answer.
  @Test func theNumberInputOfAFieldWithNoMinimumAndNoAnswerIsEmpty() async {
    let text = await ControlProbe.read(Self.controlIdentifier, in: Self.stepperField(), accessibilityValue(of:))

    #expect(text == Self.noAnswerText)
  }

  /// A production change that fails this test: a boolean field shows a
  /// switch in place of a checkbox (HIG Toggles, macOS: "To present a single
  /// setting that can be on or off, prefer a checkbox.").
  @Test func theBooleanFieldIsACheckbox() async {
    let field = ElicitationToggleField(context: Self.context(.boolean))

    let role = await ControlProbe.read(Self.controlIdentifier, in: field, accessibilityRole(of:))

    #expect(role == NSAccessibility.Role.checkBox.rawValue)
  }

  /// A production change that fails this test: the checkbox of a boolean
  /// field has no accessibility label, or a label that is not the title of
  /// the field.
  @Test func theCheckboxOfABooleanFieldHasTheTitleOfTheFieldAsItsLabel() async {
    let field = ElicitationToggleField(context: Self.context(.boolean))

    let label = await ControlProbe.read(Self.controlIdentifier, in: field, accessibilityLabel(of:))

    #expect(label == ElicitationTestFields.field(.boolean).title)
  }

  /// A production change that fails this test: the check box of a choice of
  /// a multi-choice field draws its title in a font that is not the `ui`
  /// face of the theme.
  @Test func theCheckBoxOfAChoiceTakesTheUIFaceOfTheTheme() async throws {
    let field = ElicitationMultiChoiceField(context: Self.context(ElicitationTestFields.multiChoice()))
    let choice = ElicitationFieldView.choiceIdentifier(
      for: Self.name, value: ElicitationTestFields.defaultChoiceValues[0])

    let frames = try #require(await ControlProbe.frames(of: choice, in: field, enlarging: .ui))

    #expect(frames.themed.width > frames.plain.width)
  }

  /// A radio group field over ``ElicitationTestFields/defaultChoiceValues``
  /// that reads and writes `box`.
  ///
  /// - Parameter box: The answer of the field.
  /// - Returns: The field.
  static func radioField(box: AnswerBox = AnswerBox()) -> ElicitationSingleChoiceField {
    ElicitationSingleChoiceField(
      context: context(.singleChoice(ElicitationTestFields.choices(ElicitationTestFields.defaultChoiceValues)), box: box))
  }

  /// The accessibility identifier of the radio group of the radio field.
  static var radioGroupIdentifier: String { ElicitationSingleChoiceField.radioGroupIdentifier(for: name) }

  /// A production change that fails this test: the choices of a
  /// single-choice field are plain buttons, so VoiceOver reads no radio
  /// group.
  @Test func theChoicesOfASingleChoiceFieldAreARadioGroup() async {
    let role = await ControlProbe.read(Self.radioGroupIdentifier, in: Self.radioField(), accessibilityRole(of:))

    #expect(role == NSAccessibility.Role.radioGroup.rawValue)
  }

  /// A production change that fails this test: the action of a choice of
  /// the radio group does not write the value of the choice.
  @Test func theActionOfARadioChoiceWritesItsValue() async {
    let box = AnswerBox()
    let choice = ElicitationTestFields.defaultChoiceValues[1]

    _ = await ControlProbe.read(Self.radioGroupIdentifier, in: Self.radioField(box: box)) {
      performAccessibilityCustomAction(named: choice, on: $0)
    }

    #expect(box.value == .string(choice))
  }

  /// A production change that fails this test: a choice with no description
  /// gets its title as its tooltip (HIG Offering help: "In general, avoid
  /// repeating a control’s name in its tooltip.").
  @Test func aChoiceWithNoDescriptionHasNoTooltip() {
    let choice = ElicitationFieldSchema.Choice(const: "c0", title: "Choice 0")

    #expect(ElicitationMultiChoiceField.tooltip(of: choice).isEmpty)
  }

  /// A menu field over ``menuChoiceValues`` that reads and writes `box`.
  ///
  /// - Parameter box: The answer of the field.
  /// - Returns: The field.
  static func menuField(box: AnswerBox = AnswerBox()) -> ElicitationSingleChoiceField {
    ElicitationSingleChoiceField(
      context: context(.singleChoice(ElicitationTestFields.choices(menuChoiceValues)), box: box))
  }

  /// The accessibility identifier of the menu of the menu field.
  static var menuIdentifier: String { ElicitationSingleChoiceField.menuIdentifier(for: name) }

  /// A production change that fails this test: the menu of a single-choice
  /// field is a system `Picker` in place of the EditorKit `ChoiceField`,
  /// which names the item of no selection and each choice as an
  /// accessibility action.
  @Test func theMenuNamesTheItemOfNoSelectionAndEachChoiceAsAnAction() async {
    let names = await ControlProbe.read(Self.menuIdentifier, in: Self.menuField(), accessibilityCustomActionNames(of:))

    #expect(names == [ElicitationSingleChoiceField.noSelectionTitle] + Self.menuChoiceValues)
  }

  /// A production change that fails this test: the action of a choice of
  /// the menu does not write the value of the choice.
  @Test func theActionOfAChoiceWritesItsValue() async {
    let box = AnswerBox()
    let choice = Self.menuChoiceValues[1]

    _ = await ControlProbe.read(Self.menuIdentifier, in: Self.menuField(box: box)) {
      performAccessibilityCustomAction(named: choice, on: $0)
    }

    #expect(box.value == .string(choice))
  }

  /// A production change that fails this test: the item of no selection
  /// does not remove the answer, so a person cannot clear an optional
  /// choice.
  @Test func theActionOfNoSelectionRemovesTheAnswer() async {
    let box = AnswerBox(.string(Self.menuChoiceValues[0]))

    _ = await ControlProbe.read(Self.menuIdentifier, in: Self.menuField(box: box)) {
      performAccessibilityCustomAction(named: ElicitationSingleChoiceField.noSelectionTitle, on: $0)
    }

    #expect(box.value == nil)
  }
}
