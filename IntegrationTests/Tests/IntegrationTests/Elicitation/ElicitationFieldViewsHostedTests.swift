@testable import AgentViewKit
import AgentViewKitTestSupport
import AppKit
import EditorInspectorTestSupport
import EditorSwiftUI
import EditorTestSupport
import FoundationModelsACP
import SwiftUI
import Testing

/// Shows one field for a box. The body makes the context again on each
/// change, so that the validation state is current.
struct HostedField: View {
  let schema: ElicitationFieldSchema
  let box: AnswerBox

  var body: some View {
    ElicitationFieldView(context: ElicitationFieldContext(schema: schema, value: box.binding))
  }
}

/// Shows one text field with a model that the test gives. The body makes
/// the context again on each change, as a form does.
struct HostedTextField: View {
  let schema: ElicitationFieldSchema
  let box: AnswerBox
  let model: EditorModel

  var body: some View {
    ElicitationTextField(
      context: ElicitationFieldContext(schema: schema, value: box.binding), model: model)
  }
}

@Suite(.serialized, .hostedSerially) @MainActor struct ElicitationFieldViewsHostedTests {
  /// The size of a hosted field.
  static let fieldSize = CGSize(width: 480, height: 400)

  /// Makes a field schema.
  static func field(
    _ name: String,
    _ kind: ElicitationFieldSchema.Kind,
    required: Bool = false
  ) -> ElicitationFieldSchema {
    ElicitationFieldSchema(
      name: name, title: name.capitalized, description: nil, required: required, kind: kind,
      defaultValue: nil)
  }

  /// Makes `count` choices with the values `c0`, `c1`, and so on.
  static func choices(_ count: Int) -> [ElicitationFieldSchema.Choice] {
    (0..<count).map { .init(const: "c\($0)", title: "Choice \($0)") }
  }

  /// Mounts one field.
  static func mount(_ schema: ElicitationFieldSchema, box: AnswerBox)
    -> HostedViewHarness<HostedField>
  {
    let harness = HostedViewHarness(HostedField(schema: schema, box: box), size: fieldSize)
    harness.render()
    return harness
  }

  // MARK: - Text

  @Test func theTextFieldWritesAnEditToTheBinding() {
    let schema = Self.field("name", .text(minLength: nil, maxLength: 40, pattern: nil, format: nil))
    let box = AnswerBox()
    let model = EditorModel("")
    let harness = HostedViewHarness(
      HostedTextField(schema: schema, box: box, model: model), size: Self.fieldSize)
    defer { harness.close() }
    harness.render()

    #expect(harness.element(identifier: ElicitationFieldView.controlIdentifier(for: "name")) != nil)
    model.replaceAll("Ada")
    harness.render()
    #expect(box.value == .string("Ada"))

    model.replaceAll("")
    harness.render()
    #expect(box.value == nil)
  }

  @Test func theTextFieldShowsAChangeOfTheBinding() {
    let schema = Self.field("name", .text(minLength: nil, maxLength: 40, pattern: nil, format: nil))
    let box = AnswerBox(.string("first"))
    let model = EditorModel("")
    let harness = HostedViewHarness(
      HostedTextField(schema: schema, box: box, model: model), size: Self.fieldSize)
    defer { harness.close() }
    harness.render()
    #expect(model.text == "first")

    box.value = .string("second")
    harness.render()
    #expect(model.text == "second")
  }

  @Test func theDefaultTextFieldMountsItsControl() {
    let schema = Self.field("bio", .text(minLength: nil, maxLength: nil, pattern: nil, format: nil))
    let harness = Self.mount(schema, box: AnswerBox())
    defer { harness.close() }

    #expect(harness.element(identifier: ElicitationFieldView.identifier(for: "bio")) != nil)
    #expect(harness.element(identifier: ElicitationFieldView.controlIdentifier(for: "bio")) != nil)
  }

  /// The text view of a multi-line field carries the title of the field as
  /// its accessibility label, as the text view of a one-line field does.
  @Test func theTextViewOfAMultiLineFieldCarriesTheTitleAsItsLabel() {
    let schema = Self.field("bio", .text(minLength: nil, maxLength: nil, pattern: nil, format: nil))
    let harness = Self.mount(schema, box: AnswerBox())
    defer { harness.close() }

    #expect(harness.element(identifier: ElicitationFieldView.controlIdentifier(for: "bio"))?.label == schema.title)
  }

  @Test func onlyALongOrUnboundedTextIsMultiLine() {
    func kind(_ maxLength: Int?) -> ElicitationFieldSchema.Kind {
      .text(minLength: nil, maxLength: maxLength, pattern: nil, format: nil)
    }
    #expect(ElicitationTextField.isMultiLine(kind(nil)))
    #expect(ElicitationTextField.isMultiLine(kind(201)))
    #expect(!ElicitationTextField.isMultiLine(kind(200)))
    #expect(!ElicitationTextField.isMultiLine(.boolean))
  }

  // MARK: - Number

  @Test func theNumberInputBesideTheStepperShowsTheAnswer() {
    // The harness does not increment a stepper. See
    // `HostedViewHarness.perform(_:on:)`. The test of a bounded field
    // presses the up button of the stepper.
    let schema = Self.field("count", .number(integer: true, minimum: nil, maximum: nil))
    let harness = Self.mount(schema, box: AnswerBox(.number(3)))
    defer { harness.close() }

    #expect(harness.inspectorDriver.value(of: ElicitationFieldView.controlIdentifier(for: "count")) == "3")
    // The stepper is EditorKit's `StepperField`: an up and a down button
    // whose identifiers are the id of the field with `.increase` and
    // `.decrease` after it.
    #expect(harness.element(identifier: ElicitationFieldView.controlIdentifier(for: "count") + ".increase") != nil)
  }

  /// A change of the answer from outside the number input, as the stepper
  /// writes it through the same binding, shows the new number in the input.
  @Test func theNumberInputShowsAChangeOfTheAnswer() throws {
    let schema = Self.field("count", .number(integer: true, minimum: nil, maximum: nil))
    let box = AnswerBox(.number(3))
    let harness = Self.mount(schema, box: box)
    defer { harness.close() }

    box.value = .number(7)
    harness.render()

    #expect(harness.inspectorDriver.textView(ElicitationFieldView.controlIdentifier(for: "count"))?.string == "7")
  }

  /// The integer input reads the answer as the nearest whole number, and an
  /// answer past the range of `Int` reads as the nearest end of that range.
  @Test(arguments: [
    (2.6, 3), (-2.6, -3), (1e300, Int.max), (-1e300, Int.min),
  ])
  func theIntegerInputReadsTheNearestWholeNumber(answer: Double, whole: Int) {
    #expect(ElicitationNumberField.wholeNumber(nearest: answer) == whole)
  }

  /// A production change that fails this test: a field with a minimum and
  /// a maximum shows a slider, so it has no stepper to press, or its up
  /// button steps from a shown minimum, and not from no answer to the
  /// minimum.
  @Test func theUpButtonOfABoundedFieldWithNoAnswerGoesToTheMinimum() throws {
    let schema = Self.field("level", .number(integer: true, minimum: 2, maximum: 10))
    let box = AnswerBox()
    let harness = Self.mount(schema, box: box)
    defer { harness.close() }

    try harness.perform(.press, on: ElicitationFieldView.controlIdentifier(for: "level") + ".increase")

    #expect(box.value == .number(2))
  }

  /// A production change that fails this test: a field with a minimum and
  /// a maximum shows its number in a read-only readout, so the exact number
  /// cannot be typed.
  @Test func aTypedNumberOfABoundedFieldWritesTheAnswer() throws {
    let schema = Self.field("level", .number(integer: true, minimum: 2, maximum: 10))
    let box = AnswerBox()
    let harness = Self.mount(schema, box: box)
    defer { harness.close() }
    let control = ElicitationFieldView.controlIdentifier(for: "level")

    try harness.inspectorDriver.replace(with: "7", in: control)

    #expect(box.value == .number(7))
  }

  // MARK: - Toggle

  @Test func theToggleWritesABoolean() throws {
    let box = AnswerBox()
    let harness = Self.mount(Self.field("agree", .boolean), box: box)
    defer { harness.close() }

    try harness.perform(.press, on: ElicitationFieldView.controlIdentifier(for: "agree"))
    #expect(box.value == .bool(true))
  }

  // MARK: - Date

  /// The locale of a hosted date field: fixed, so that the field shows and
  /// reads the same numeric date on every machine.
  static let dateLocale = Locale(identifier: "en_US")

  /// The `date` answer of the date tests.
  static let dayAnswer = "2026-11-05"

  /// ``dayAnswer`` as the input of a date field shows it in ``dateLocale``.
  static let dayText = "11/5/2026"

  /// The `date-time` answer that the date-time test types, on a whole minute,
  /// as the input of a date and a time sets it.
  static let dateTimeAnswer = "2026-11-05T14:30:00Z"

  /// ``dateTimeAnswer`` as the input of a date-time field types it in
  /// ``dateLocale`` and in UTC: the numeric date and the short time, with a
  /// plain space before PM.
  static let dateTimeText = "11/5/2026, 2:30 PM"

  /// Mounts one date field in ``dateLocale`` and in UTC.
  ///
  /// - Parameters:
  ///   - schema: The schema of the date field.
  ///   - box: The box of the answer.
  /// - Returns: The harness of the field.
  static func mountDate(_ schema: ElicitationFieldSchema, box: AnswerBox) -> HostedViewHarness<some View> {
    let harness = HostedViewHarness(
      HostedField(schema: schema, box: box)
        .environment(\.locale, dateLocale)
        .environment(\.timeZone, .gmt),
      size: fieldSize)
    harness.render()
    return harness
  }

  @Test func theDateInputShowsTheAnswerInTheNumericDateOfTheLocale() {
    let harness = Self.mountDate(Self.field("day", .date(dateTime: false)), box: AnswerBox(.string(Self.dayAnswer)))
    defer { harness.close() }

    #expect(harness.inspectorDriver.textView(ElicitationFieldView.controlIdentifier(for: "day"))?.string == Self.dayText)
  }

  @Test func aTypedDateWritesAFullDate() throws {
    let box = AnswerBox()
    let harness = Self.mountDate(Self.field("day", .date(dateTime: false)), box: box)
    defer { harness.close() }
    let control = ElicitationFieldView.controlIdentifier(for: "day")

    try harness.inspectorDriver.replace(with: Self.dayText, in: control)
    try harness.inspectorDriver.commit(control)

    #expect(box.value == .string(Self.dayAnswer))
  }

  /// A commit of the empty input removes the answer, so an optional date can
  /// stay empty.
  @Test func anEmptyDateRemovesTheAnswer() throws {
    let box = AnswerBox(.string(Self.dayAnswer))
    let harness = Self.mountDate(Self.field("day", .date(dateTime: false)), box: box)
    defer { harness.close() }
    let control = ElicitationFieldView.controlIdentifier(for: "day")

    try harness.inspectorDriver.replace(with: "", in: control)
    try harness.inspectorDriver.commit(control)

    #expect(box.value == nil)
  }

  /// A typed date and time of a `date-time` field writes its RFC 3339 time,
  /// in UTC.
  @Test func aTypedDateTimeWritesItsTimeInUTC() throws {
    let box = AnswerBox()
    let harness = Self.mountDate(Self.field("when", .date(dateTime: true)), box: box)
    defer { harness.close() }
    let control = ElicitationFieldView.controlIdentifier(for: "when")

    try harness.inspectorDriver.replace(with: Self.dateTimeText, in: control)
    try harness.inspectorDriver.commit(control)

    #expect(box.value == .string(Self.dateTimeAnswer))
  }

  // MARK: - Single choice

  @Test func fiveChoicesRenderRadiosThatWriteTheValue() throws {
    let box = AnswerBox()
    let harness = Self.mount(Self.field("color", .singleChoice(Self.choices(5))), box: box)
    defer { harness.close() }

    #expect(
      harness.element(identifier: ElicitationSingleChoiceField.radioGroupIdentifier(for: "color"))
        != nil)
    #expect(
      harness.element(identifier: ElicitationSingleChoiceField.menuIdentifier(for: "color")) == nil)
    try harness.perform(.pick("Choice 3"), on: ElicitationSingleChoiceField.radioGroupIdentifier(for: "color"))
    #expect(box.value == .string("c3"))
  }

  /// A production change that fails this test: the choices are plain
  /// buttons, so VoiceOver reads no radio group.
  @Test func theChoicesAreARadioGroup() {
    let harness = Self.mount(Self.field("color", .singleChoice(Self.choices(5))), box: AnswerBox())
    defer { harness.close() }

    let group = harness.element(identifier: ElicitationSingleChoiceField.radioGroupIdentifier(for: "color"))
    #expect(group?.role == NSAccessibility.Role.radioGroup.rawValue)
  }

  @Test func sixChoicesRenderAMenu() {
    let harness = Self.mount(Self.field("color", .singleChoice(Self.choices(6))), box: AnswerBox())
    defer { harness.close() }

    let menu = harness.element(
      identifier: ElicitationSingleChoiceField.menuIdentifier(for: "color"))
    #expect(menu?.role == NSAccessibility.Role.popUpButton.rawValue)
    #expect(
      harness.element(identifier: ElicitationSingleChoiceField.radioGroupIdentifier(for: "color"))
        == nil)
  }

  // MARK: - Descriptions of choices

  /// The description of the described choice of the tests.
  static let choiceDescription = "Runs the unit tests."

  /// Makes three choices; the second has ``choiceDescription``.
  static func describedChoices() -> [ElicitationFieldSchema.Choice] {
    var choices = Self.choices(3)
    choices[1].description = choiceDescription
    return choices
  }

  /// A production change that fails this test: the description of a choice
  /// of a multi-choice field is no hint of its check box, so VoiceOver does
  /// not read it, or it is the tooltip again.
  @Test func theDescriptionOfAChoiceIsTheHintOfItsCheckbox() throws {
    let kind = ElicitationFieldSchema.Kind.multiChoice(Self.describedChoices(), minItems: nil, maxItems: nil)
    let harness = Self.mount(Self.field("tags", kind), box: AnswerBox())
    defer { harness.close() }

    let described = harness.element(identifier: ElicitationFieldView.choiceIdentifier(for: "tags", value: "c1"))
    #expect(described?.label == "Choice 1")
    #expect(described?.hint == Self.choiceDescription)
  }

  /// A production change that fails this test: a choice with no description
  /// gets a hint, such as its title.
  @Test func aChoiceWithNoDescriptionHasNoHint() throws {
    let kind = ElicitationFieldSchema.Kind.multiChoice(Self.describedChoices(), minItems: nil, maxItems: nil)
    let harness = Self.mount(Self.field("tags", kind), box: AnswerBox())
    defer { harness.close() }

    let plain = harness.element(identifier: ElicitationFieldView.choiceIdentifier(for: "tags", value: "c0"))
    #expect(plain?.hint == nil)
  }

  /// A production change that fails this test: the description of a choice
  /// of a radio group is no hint of its radio button.
  @Test func theDescriptionOfAChoiceIsTheHintOfItsRadioButton() throws {
    let kind = ElicitationFieldSchema.Kind.singleChoice(Self.describedChoices())
    let harness = Self.mount(Self.field("color", kind), box: AnswerBox())
    defer { harness.close() }

    let radios = harness.elements(under: ElicitationSingleChoiceField.radioGroupIdentifier(for: "color"))
      .filter { $0.role == NSAccessibility.Role.radioButton.rawValue }
    #expect(radios.first { $0.label == "Choice 1" }?.hint == Self.choiceDescription)
  }

  // MARK: - Multi choice

  @Test func checksWriteTheValuesInChoiceOrder() throws {
    let kind = ElicitationFieldSchema.Kind.multiChoice(
      Self.choices(3), minItems: nil, maxItems: nil)
    let box = AnswerBox()
    let harness = Self.mount(Self.field("tags", kind), box: box)
    defer { harness.close() }

    try harness.perform(.press, on: ElicitationFieldView.choiceIdentifier(for: "tags", value: "c2"))
    try harness.perform(.press, on: ElicitationFieldView.choiceIdentifier(for: "tags", value: "c0"))
    #expect(box.value == .array([.string("c0"), .string("c2")]))

    try harness.perform(.press, on: ElicitationFieldView.choiceIdentifier(for: "tags", value: "c2"))
    #expect(box.value == .array([.string("c0")]))
  }

  @Test func aFurtherCheckIsDisabledAtMaxItems() throws {
    let kind = ElicitationFieldSchema.Kind.multiChoice(Self.choices(3), minItems: nil, maxItems: 2)
    let box = AnswerBox(.array([.string("c0"), .string("c1")]))
    let harness = Self.mount(Self.field("tags", kind), box: box)
    defer { harness.close() }

    let third = ElicitationFieldView.choiceIdentifier(for: "tags", value: "c2")
    let first = ElicitationFieldView.choiceIdentifier(for: "tags", value: "c0")
    #expect(harness.element(identifier: third)?.isEnabled == false)
    #expect(harness.element(identifier: first)?.isEnabled == true)
    _ = try? harness.perform(.press, on: third)
    #expect(box.value == .array([.string("c0"), .string("c1")]))

    try harness.perform(.press, on: first)
    #expect(box.value == .array([.string("c1")]))
    #expect(harness.element(identifier: third)?.isEnabled == true)
  }

  @Test func uncheckingTheLastCheckRemovesTheAnswer() throws {
    let kind = ElicitationFieldSchema.Kind.multiChoice(Self.choices(3), minItems: 1, maxItems: nil)
    let box = AnswerBox()
    let harness = Self.mount(Self.field("tags", kind), box: box)
    defer { harness.close() }
    let first = ElicitationFieldView.choiceIdentifier(for: "tags", value: "c0")

    try harness.perform(.press, on: first)
    #expect(box.value == .array([.string("c0")]))

    try harness.perform(.press, on: first)
    #expect(box.value == nil)
  }

  // MARK: - Chrome

  @Test func aRequiredEmptyFieldShowsItsError() {
    let harness = Self.mount(Self.field("agree", .boolean, required: true), box: AnswerBox())
    defer { harness.close() }

    let errors = harness.element(identifier: ElicitationFieldView.errorsIdentifier(for: "agree"))
    #expect(errors?.label?.contains("Required") == true)
  }

  @Test func aValidFieldShowsNoError() {
    let harness = Self.mount(
      Self.field("agree", .boolean, required: true), box: AnswerBox(.bool(false)))
    defer { harness.close() }

    #expect(harness.element(identifier: ElicitationFieldView.errorsIdentifier(for: "agree")) == nil)
  }

  // MARK: - Overrides

  @Test func anOverrideForOneKindReplacesOnlyThatKind() {
    let toggle = Self.field("agree", .boolean)
    let number = Self.field("count", .number(integer: true, minimum: nil, maximum: nil))
    let toggleBox = AnswerBox()
    let numberBox = AnswerBox()
    let harness = HostedViewHarness(
      VStack {
        HostedField(schema: toggle, box: toggleBox)
        HostedField(schema: number, box: numberBox)
      }
      .elicitationToggleField { context in
        Text("Custom \(context.schema.title)")
          .accessibilityIdentifier("custom-toggle")
      },
      size: Self.fieldSize)
    defer { harness.close() }
    harness.render()

    #expect(harness.element(identifier: "custom-toggle")?.label == "Custom Agree")
    #expect(harness.element(identifier: ElicitationFieldView.identifier(for: "agree")) != nil)
    #expect(
      harness.element(identifier: ElicitationFieldView.controlIdentifier(for: "agree")) == nil)
    #expect(
      harness.element(identifier: ElicitationFieldView.controlIdentifier(for: "count")) != nil)
  }

  @Test func eachKindHasItsOwnSlot() {
    let kinds: [ElicitationFieldSchema.Kind] = [
      .text(minLength: nil, maxLength: nil, pattern: nil, format: nil),
      .number(integer: false, minimum: nil, maximum: nil),
      .boolean,
      .date(dateTime: false),
      .singleChoice(Self.choices(1)),
      .multiChoice(Self.choices(1), minItems: nil, maxItems: nil),
    ]
    #expect(Set(kinds.map(ElicitationFieldSlot.init)) == Set(ElicitationFieldSlot.allCases))
  }
}
