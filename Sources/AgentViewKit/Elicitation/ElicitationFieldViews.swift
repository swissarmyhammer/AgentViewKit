import EditorCore
import EditorInspector
import EditorStyle
import EditorSwiftUI
import EditorTheme
import FoundationModelsACP
import SwiftUI

// MARK: - Field view

/// The view of one elicitation field (plan.md §13.1, §13.2).
///
/// The view reads the slot of ``ElicitationFieldSchema/kind``. When the
/// environment has an override for that slot, the view shows the override.
/// Otherwise the view shows the default field view of the kind. Set an
/// override with a typed modifier, such as
/// ``SwiftUI/View/elicitationTextField(_:)``.
public struct ElicitationFieldView: View {
  /// The start of the accessibility identifier of each field.
  public static let identifierPrefix = "elicitation-field-"

  /// The context of the field.
  let context: ElicitationFieldContext

  @Environment(\.elicitationFieldOverrides) private var overrides

  /// Makes the view of a field.
  ///
  /// - Parameter context: The context of the field.
  public init(context: ElicitationFieldContext) {
    self.context = context
  }

  /// The accessibility identifier of the field named `name`.
  ///
  /// - Parameter name: The property name of the field.
  /// - Returns: `elicitation-field-<name>`.
  public static func identifier(for name: String) -> String {
    AccessibilityIdentifier.make(prefix: identifierPrefix, value: name)
  }

  /// The accessibility identifier of the main control of the field named
  /// `name`.
  ///
  /// - Parameter name: The property name of the field.
  /// - Returns: `elicitation-field-<name>-control`.
  public static func controlIdentifier(for name: String) -> String {
    identifier(for: name) + "-control"
  }

  /// The accessibility identifier of the control of one choice of the field
  /// named `name`.
  ///
  /// - Parameters:
  ///   - name: The property name of the field.
  ///   - value: The value of the choice.
  /// - Returns: `elicitation-field-<name>-choice-<value>`.
  public static func choiceIdentifier(for name: String, value: String) -> String {
    identifier(for: name) + "-choice-" + value
  }

  /// The accessibility identifier of the validation messages of the field
  /// named `name`.
  ///
  /// - Parameter name: The property name of the field.
  /// - Returns: `elicitation-field-<name>-errors`.
  public static func errorsIdentifier(for name: String) -> String {
    identifier(for: name) + "-errors"
  }

  public var body: some View {
    if let override = overrides[ElicitationFieldSlot(context.schema.kind)] {
      override(context)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(context.identifier)
    } else {
      defaultField
    }
  }

  /// The default field view of the kind of the field.
  @ViewBuilder
  private var defaultField: some View {
    switch context.schema.kind {
    case .text:
      ElicitationTextField(context: context)
    case .number:
      ElicitationNumberField(context: context)
    case .boolean:
      ElicitationToggleField(context: context)
    case .date:
      ElicitationDateField(context: context)
    case .singleChoice:
      ElicitationSingleChoiceField(context: context)
    case .multiChoice:
      ElicitationMultiChoiceField(context: context)
    }
  }
}

// MARK: - Chrome

/// The parts that each default field view shows around its control: the
/// title, the required mark, the description, and the validation messages.
///
/// A control that shows the title of the field itself, such as the checkbox
/// of a boolean field, gets a chrome with no title (`showsTitle: false`), so
/// the title shows one time. The control then shows the required mark
/// (``ElicitationRequiredMark``) beside its title.
///
/// The chrome is one accessibility container with the identifier of the
/// field.
struct ElicitationFieldChrome<Control: View>: View {
  /// The context of the field.
  let context: ElicitationFieldContext

  /// Whether the chrome shows the title of the field and its required mark
  /// above the control.
  let showsTitle: Bool

  /// The control of the field.
  let control: Control

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.placedSecondary) private var placedSecondary

  /// Makes the chrome.
  ///
  /// - Parameters:
  ///   - context: The context of the field.
  ///   - showsTitle: Whether the chrome shows the title above the control.
  ///     `false` for a control that shows the title itself.
  ///   - control: The control of the field.
  init(context: ElicitationFieldContext, showsTitle: Bool = true, @ViewBuilder control: () -> Control) {
    self.context = context
    self.showsTitle = showsTitle
    self.control = control()
  }

  var body: some View {
    let schema = context.schema
    VStack(alignment: .leading, spacing: editorStyle.spacing.xs) {
      if showsTitle {
        HStack(spacing: editorStyle.spacing.xs) {
          Text(schema.title)
            .font(editorTheme.font(for: .ui, style: .headline))
          ElicitationRequiredMark(isRequired: schema.required)
        }
      }
      if let description = schema.description {
        Text(description)
          .font(editorTheme.font(for: .ui, style: .caption))
          .foregroundStyle(placedSecondary)
      }
      control
      if !context.validation.errors.isEmpty {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(context.validation.errors, id: \.self) { message in
            Text(message)
          }
        }
        .font(editorTheme.font(for: .ui, style: .caption))
        .foregroundStyle(editorTheme.severityError)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(ElicitationFieldView.errorsIdentifier(for: schema.name))
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier(context.identifier)
  }
}

/// The mark of a field that must have an answer: a red asterisk, which
/// VoiceOver reads as "Required". A field that can stay empty shows no mark.
struct ElicitationRequiredMark: View {
  /// The text that VoiceOver reads for the mark.
  static var label: String { String(localized: "Required", bundle: .module) }

  /// Whether the field must have an answer.
  let isRequired: Bool

  @Environment(\.editorTheme) private var editorTheme

  var body: some View {
    if isRequired {
      Text(verbatim: "*")
        .foregroundStyle(editorTheme.severityError)
        .accessibilityLabel(Self.label)
    }
  }
}

// MARK: - Text

/// The default view of a text field (plan.md §13.1).
///
/// The view shows an EditorKit input. The input is one line when the field
/// has a `maxLength` of ``multiLineThreshold`` or less. Otherwise the input
/// has more lines. Each edit writes the text to the binding. An empty text
/// writes `nil`.
public struct ElicitationTextField: View {
  /// The largest `maxLength` of a one-line input.
  public static let multiLineThreshold = 200

  /// The smallest height of a multi-line input, in points at the default theme
  /// font.
  static let multiLineMinimumHeight: CGFloat = 60

  /// The context of the field.
  let context: ElicitationFieldContext
  /// The model that the host gives, or `nil` when the view keeps its own.
  let suppliedModel: EditorModel?

  @ThemeFontScale(.display) private var fontScale

  /// The model that the view keeps when the host gives no model.
  @State private var ownModel = OwnModelSlot(editable: true)

  /// Makes a text field that keeps its own model.
  ///
  /// - Parameter context: The context of the field.
  public init(context: ElicitationFieldContext) {
    self.init(context: context, model: nil)
  }

  /// Makes a text field that edits `model`.
  ///
  /// The view changes the text of `model` to the answer of the binding, and
  /// writes each edit of `model` to the binding.
  ///
  /// The host must give a model with the secrecy of ``secrecy(of:)``, or a
  /// stronger secrecy, such as `EditorModel(text, secrecy: .secret)` for a
  /// sensitive answer (``ElicitationFieldContext/isSensitive``). The view
  /// does not use a model with a weaker secrecy: it stops a debug build with
  /// an assertion, and in a release build it edits its own model with the
  /// secrecy of ``secrecy(of:)``.
  ///
  /// - Parameters:
  ///   - context: The context of the field.
  ///   - model: The model to edit, or `nil` to keep an own model.
  public init(context: ElicitationFieldContext, model: EditorModel?) {
    self.context = context
    self.suppliedModel = model
  }

  /// The secrecy of the answer of a field
  /// (``secrecy(key:isSensitive:)`` with the property name of the field).
  ///
  /// - Parameter context: The context of the field.
  /// - Returns: The secrecy of the model of the field.
  public static func secrecy(of context: ElicitationFieldContext) -> EditorSecrecy {
    secrecy(key: context.schema.name, isSensitive: context.isSensitive)
  }

  /// The secrecy of the answer of a field:
  ///
  /// - EditorKit's `secret` for a sensitive answer
  ///   (``ElicitationFieldContext/isSensitive``): the field shows bullets.
  /// - EditorKit's `credential` when the request is not sensitive, but the
  ///   key names a secret by EditorKit's word rule
  ///   (`EditorSecrecy.namesSecret(_:)`), such as `apiKey` or `password`: the
  ///   field shows the answer, but no undo entry, cancel entry or log holds it.
  /// - `plain` for each other answer.
  ///
  /// - Parameters:
  ///   - key: The property name of the field in the schema of the request.
  ///   - isSensitive: Whether the request is sensitive.
  /// - Returns: The secrecy of the model of the field.
  public static func secrecy(key: String, isSensitive: Bool) -> EditorSecrecy {
    if isSensitive { return .secret }
    return EditorSecrecy.namesSecret(key) ? .credential : .plain
  }

  /// The model that the field edits: `supplied` when its secrecy is as
  /// strong as ``secrecy(of:)`` (plain, then credential, then secret), and
  /// otherwise the model of `slot` with the secrecy of ``secrecy(of:)``.
  ///
  /// The model of an answer whose key names a secret is EditorKit's
  /// credential model: the field shows the answer, but no undo entry, cancel
  /// entry or log holds it. The model of a sensitive answer is EditorKit's
  /// secret model. Both the one-line `SingleLineField` and the multi-line
  /// `EditorView` show a bullet for each character, and the text never
  /// enters the text storage of the text view. No undo entry and no cancel
  /// entry holds the answer, so ⌘Z does not bring it back after Esc. Copy and
  /// Cut are not available. The field offers no completion and no spell
  /// check. The text view is a secure text field for accessibility, and the
  /// keyboard input is secure while the field has the focus. A log, a
  /// description or a dump of the model shows no answer. The `text` of the
  /// model is the answer, so the form sends the answer that the user typed.
  ///
  /// - Parameters:
  ///   - supplied: The model that the host gives, or `nil`.
  ///   - slot: The slot of the own model of the view.
  ///   - text: The text of a new own model.
  ///   - context: The context of the field.
  /// - Returns: The model.
  static func model(
    supplied: EditorModel?, own slot: OwnModelSlot, text: String, context: ElicitationFieldContext
  ) -> EditorModel {
    if let supplied, isStrongEnough(supplied.secrecy, for: context) {
      return supplied
    }
    return slot.model(text: text, secrecy: secrecy(of: context))
  }

  /// Whether a model of `secrecy` is secret enough for the answer of
  /// `context`: its secrecy is as strong as ``secrecy(of:)``.
  ///
  /// - Parameters:
  ///   - secrecy: The secrecy of a model.
  ///   - context: The context of the field.
  /// - Returns: `true` when the model can hold the answer.
  static func isStrongEnough(_ secrecy: EditorSecrecy, for context: ElicitationFieldContext) -> Bool {
    strength(of: secrecy) >= strength(of: Self.secrecy(of: context))
  }

  /// The order of the secrecies: plain, then credential, then secret.
  ///
  /// - Parameter secrecy: A secrecy.
  /// - Returns: 0 for plain, 1 for credential, and 2 for secret.
  private static func strength(of secrecy: EditorSecrecy) -> Int {
    switch secrecy {
    case .plain: 0
    case .credential: 1
    case .secret: 2
    }
  }

  /// The model that the body edits (``model(supplied:own:text:context:)``).
  /// A debug build stops with an assertion when the host gives a model that
  /// is not secret enough.
  ///
  /// - Parameter answer: The current answer.
  /// - Returns: The model.
  private func editedModel(answer: String) -> EditorModel {
    if let suppliedModel, !Self.isStrongEnough(suppliedModel.secrecy, for: context) {
      assertionFailure("The model of the field \(context.schema.name) is not secret enough for its answer")
    }
    return Self.model(supplied: suppliedModel, own: ownModel, text: answer, context: context)
  }

  /// Tells whether a field of `kind` uses a multi-line input.
  ///
  /// - Parameter kind: The field kind.
  /// - Returns: `true` for a text kind with no `maxLength`, or with a
  ///   `maxLength` above ``multiLineThreshold``.
  public static func isMultiLine(_ kind: ElicitationFieldSchema.Kind) -> Bool {
    guard case .text(_, let maxLength, _, _) = kind else { return false }
    guard let maxLength else { return true }
    return maxLength > multiLineThreshold
  }

  public var body: some View {
    let answer = context.value.wrappedValue?.stringValue ?? ""
    let model = editedModel(answer: answer)
    ElicitationFieldChrome(context: context) {
      input(model: model)
        .agentTextInputEdge()
    }
    .onChange(of: answer, initial: true) {
      if model.text != answer {
        model.replaceAll(answer)
      }
    }
    .onChange(of: model.text) { _, text in
      let newValue: JSONValue? = text.isEmpty ? nil : .string(text)
      if context.value.wrappedValue != newValue {
        context.value.wrappedValue = newValue
      }
    }
  }

  /// The EditorKit input for `model`. The text view of the input carries
  /// the control identifier of the field, and the title of the field as its
  /// accessibility label. Both inputs edit in place (TestudoApp decision
  /// D255 (c)). Commit Edit keeps the edit and presses no action of the
  /// form. Esc (Cancel Edit) puts back the answer that the field had when it
  /// got the focus, and leaves the input; a focus loss keeps the answer. In
  /// an ``ElicitationView``, Return and Command-Return are Send Answer of
  /// the card, through the keymap of the card. Shift-Return is Insert New
  /// Line in the multi-line input.
  ///
  /// Each commit that ends the edit, such as a focus loss, tells the form
  /// that the person left the field (``ElicitationFieldContext/endsEdit(on:)``),
  /// so the field then shows its errors. The commit presses no action of the
  /// form: each edit already writes the answer to the binding, and Send
  /// Answer of the card sends the form (^jsjt7y8).
  ///
  /// The multi-line input is a bare `EditorView`, which opens an in-place
  /// edit only with a commit callback. Its
  /// text view is no focus target of the scope of the card
  /// (`.editorTakesScopeFocus(false)`), so a landing on the card, such as a
  /// jump, gives the keyboard focus to the card and not to the input.
  ///
  /// - Parameter model: The model to edit.
  /// - Returns: A one-line field or a multi-line editor.
  @ViewBuilder
  private func input(model: EditorModel) -> some View {
    if Self.isMultiLine(context.schema.kind) {
      EditorView(model: model)
        .onEditorCommit(context.endsEdit(on:))
        .editorTakesScopeFocus(false)
        .editorSizingMode(.intrinsic)
        .editorWrapMode(.viewportWidth)
        .editorTextAccessibilityIdentifier(context.controlIdentifier)
        .editorTextAccessibilityLabel(context.schema.title)
        // An answer is text that a person types, so it draws in the display
        // font of the theme, as the one-line `SingleLineField` does.
        .editorFontRole(.display)
        .frame(minHeight: Self.multiLineMinimumHeight * fontScale)
    } else {
      SingleLineField(model: model, id: context.identifier)
        .onEditorCommit(context.endsEdit(on:))
        .editorSizingMode(.intrinsic)
        .editorTextAccessibilityIdentifier(context.controlIdentifier)
        .editorTextAccessibilityLabel(context.schema.title)
    }
  }
}

// MARK: - Number

/// The default view of a number field (plan.md §13.1).
///
/// The view shows EditorKit's `StepperField`: a number input with an up and
/// a down button beside it, also for a field with a minimum and a maximum, so
/// a person can type the exact number (HIG Steppers: "people appreciate the
/// option to use a field to enter specific values, especially when the values
/// they use can vary widely."). While the input has the focus, Up Arrow and
/// Down Arrow are Increment and Decrement of the stepper. An integer field
/// moves in steps of one and writes whole numbers. A step stays in the
/// bounds of the schema, but a typed number past a bound stays as typed, so
/// the validator shows the error of the bound.
///
/// The number input is EditorKit's `NumberField` in the `StepperField`,
/// with the slots of a kit one-line input, in the `ui` font role of
/// EditorKit. Its text view carries
/// the control identifier of the field and the title of the field as its
/// label. Each edit writes the number that the typed text spells to the
/// answer, as a text field writes its text: the number when the whole text
/// is one number of the format of the field in the locale of the
/// environment, and no answer for an empty text or for a text that is no
/// number, so the form shows the field as not valid. A field with no answer
/// shows empty text, not the minimum or 0, so each typed number is an
/// answer, also the minimum or 0. The text that the input shows for its
/// committed number keeps the answer of that number, so an answer from
/// outside the input, which the input cannot show, stays. An integer field
/// reads its text with the integer format, which reads a fraction as its
/// whole part. Esc (Cancel Edit) puts back the text of the focus-in. A
/// commit (Commit Edit, a focus loss) finishes the edit: it shows the number
/// again in the format of the field; empty text clears the answer, and other
/// text keeps the last number. In an ``ElicitationView``, Return and
/// Command-Return are Send Answer of the card, which is available at once
/// when the typed number completes the form, as in a one-line text field.
public struct ElicitationNumberField: View {
  /// The step of the stepper.
  public static let step: Double = 1

  /// The number that a step from no answer writes, before the range
  /// clamps it: 0. A field with no minimum has an open lower end, so a step
  /// from no answer must not go to that end.
  public static let stepStart: Double = 0

  /// The text of the number input of a field with no answer: empty, not the
  /// minimum or 0, so each typed number is a change of the text.
  static let noAnswerText = ""

  /// The largest width of the stepper field, in points at the default theme
  /// font.
  static let numberInputMaximumWidth: CGFloat = 160

  /// The context of the field.
  let context: ElicitationFieldContext

  @Environment(\.locale) private var locale
  @ThemeFontScale(.ui) private var fontScale

  /// The model of the text of the number input.
  @State private var inputModel = OwnModelSlot(editable: true)

  /// The number of the last commit or step of the number input, which
  /// EditorKit's `StepperField` binds: `nil` while the field has no such
  /// number. Typing writes the answer (``typedAnswer(_:integer:minimum:)``),
  /// not this number, so the edit of the field starts from the number of the
  /// focus-in, Esc puts that number back, and a commit of a text that is no
  /// number shows that number again.
  @State private var committedNumber: Double?

  /// The model of the text of the number input: the model of `slot`, with
  /// the secrecy of the answer (``ElicitationTextField/secrecy(of:)``), so a
  /// sensitive number, such as a PIN, shows bullets and keeps no undo entry.
  ///
  /// - Parameters:
  ///   - slot: The slot of the input model of the view.
  ///   - context: The context of the field.
  /// - Returns: The model.
  static func inputModel(in slot: OwnModelSlot, context: ElicitationFieldContext) -> EditorModel {
    slot.model(text: "", secrecy: ElicitationTextField.secrecy(of: context))
  }

  /// Makes a number field.
  ///
  /// - Parameter context: The context of the field.
  public init(context: ElicitationFieldContext) {
    self.context = context
    _committedNumber = State(initialValue: context.value.wrappedValue?.doubleValue)
  }

  public var body: some View {
    ElicitationFieldChrome(context: context) {
      control
    }
  }

  /// The stepper field.
  @ViewBuilder
  private var control: some View {
    if case .number(let integer, let minimum, let maximum) = context.schema.kind {
      stepperField(numberBinding(integer: integer), integer: integer, minimum: minimum, maximum: maximum)
        .frame(maxWidth: Self.numberInputMaximumWidth * fontScale)
    }
  }

  /// The range of the stepper of a field with the schema bounds `minimum`
  /// and `maximum`. The range always has its lower end at or below its
  /// upper end, so it never traps.
  ///
  /// The schema comes from the agent, so the kit does not trust it. When
  /// `minimum` is above `maximum`, the range goes from the lower bound to
  /// the higher bound, and the field keeps its stepper. This is clearer for
  /// the user than a field with no stepper: the field has the same layout
  /// as each other number field, the stepper stays between the two numbers
  /// of the schema, and the validator still reports the schema bounds as
  /// they are, so its messages tell the user what the agent asks for.
  ///
  /// A missing bound, or a bound that is not a number, leaves that end
  /// open at the largest finite number.
  ///
  /// - Parameters:
  ///   - minimum: The `minimum` of the schema.
  ///   - maximum: The `maximum` of the schema.
  /// - Returns: The range of the stepper.
  static func stepperRange(minimum: Double?, maximum: Double?) -> ClosedRange<Double> {
    let lower = minimum.flatMap(Self.usableBound) ?? -.greatestFiniteMagnitude
    let upper = maximum.flatMap(Self.usableBound) ?? .greatestFiniteMagnitude
    return min(lower, upper)...max(lower, upper)
  }

  /// The largest whole number that a JSON number holds with no loss: 2^53 - 1.
  static let largestExactWholeNumber = 9_007_199_254_740_991

  /// The range of the stepper of an integer field with the schema bounds
  /// `minimum` and `maximum`: the whole numbers of
  /// ``stepperRange(minimum:maximum:)``.
  ///
  /// Each bound that is not whole rounds into the range of the schema, so a
  /// step never goes past a bound of the schema. Each bound stays in the
  /// whole numbers that a JSON number holds with no loss
  /// (``largestExactWholeNumber``), so the width of the range fits in `Int`,
  /// as EditorKit's `StepperField` needs. When no whole number is between
  /// the bounds, the range goes from the lower to the higher of the two
  /// rounded bounds, so it never traps.
  ///
  /// - Parameters:
  ///   - minimum: The `minimum` of the schema.
  ///   - maximum: The `maximum` of the schema.
  /// - Returns: The range of the stepper of an integer field.
  static func integerStepperRange(minimum: Double?, maximum: Double?) -> ClosedRange<Int> {
    let range = stepperRange(minimum: minimum, maximum: maximum)
    let lower = exactWholeNumber(range.lowerBound.rounded(.up))
    let upper = exactWholeNumber(range.upperBound.rounded(.down))
    return min(lower, upper)...max(lower, upper)
  }

  /// The whole number `bound`, kept in the whole numbers that a JSON number
  /// holds with no loss.
  ///
  /// - Parameter bound: A whole bound of a range.
  /// - Returns: `bound`, or the nearest end of the exact whole numbers.
  private static func exactWholeNumber(_ bound: Double) -> Int {
    let limit = Double(largestExactWholeNumber)
    return Int(min(max(bound, -limit), limit))
  }

  /// `bound`, or `nil` when `bound` is not a number.
  ///
  /// - Parameter bound: A bound of the schema.
  /// - Returns: The bound that a range can use.
  private static func usableBound(_ bound: Double) -> Double? {
    bound.isNaN ? nil : bound
  }

  /// The stepper field of the field: an integer stepper for an integer
  /// field, and a number stepper for another field.
  ///
  /// The range of the stepper is the range of the schema bounds
  /// (``stepperRange(minimum:maximum:)``, or
  /// ``integerStepperRange(minimum:maximum:)`` for an integer field). A
  /// step stays in that range. A typed number outside the range stays as
  /// typed (`typedValues: .keep`), so the validator shows the error of the
  /// bound, as it does for each answer.
  ///
  /// The stepper binds an optional number, so a field with no answer shows
  /// empty text, not the minimum or 0. A typed number is a change of that
  /// empty text, also a typed minimum or 0, so it is an answer. A step from
  /// no answer goes to ``stepStart``, clamped into the range: 0, or the
  /// minimum when 0 is below it.
  ///
  /// - Parameters:
  ///   - number: The binding to the answer, or `nil` for no answer.
  ///   - integer: Whether the field takes whole numbers only.
  ///   - minimum: The `minimum` of the schema.
  ///   - maximum: The `maximum` of the schema.
  /// - Returns: The stepper field.
  private func stepperField(
    _ number: Binding<Double?>, integer: Bool, minimum: Double?, maximum: Double?
  ) -> some View {
    let model = Self.inputModel(in: inputModel, context: context)
    let committed = Binding<Double?>(
      get: { committedNumber },
      set: { newValue in
        number.wrappedValue = newValue
        committedNumber = context.value.wrappedValue?.doubleValue
      })
    return Group {
      if integer {
        stepperField(
          StepperField(
            model: model, id: context.controlIdentifier,
            value: Binding<Int?>(
              get: { committed.wrappedValue.map(Self.wholeNumber(nearest:)) },
              set: { committed.wrappedValue = $0.map(Double.init) }),
            in: Self.integerStepperRange(minimum: minimum, maximum: maximum), step: Int(Self.step),
            from: Int(Self.stepStart), typedValues: .keep))
      } else {
        stepperField(
          StepperField(
            model: model, id: context.controlIdentifier, value: committed,
            in: Self.stepperRange(minimum: minimum, maximum: maximum), step: Self.step,
            from: Self.stepStart, typedValues: .keep))
      }
    }
    .onChange(of: model.text) { _, text in
      let answer = typedAnswer(text, integer: integer)
      if context.value.wrappedValue != answer {
        context.value.wrappedValue = answer
      }
    }
    .onChange(of: context.value.wrappedValue) { _, answer in
      // A change of the answer from outside the input, such as a host
      // that writes the answer, is a new committed number.
      if answer != typedAnswer(model.text, integer: integer) {
        committedNumber = answer?.doubleValue
      }
    }
  }

  /// The answer that the text of the number input gives. The text that the
  /// input shows for the committed number (``committedNumber``, or empty
  /// text with no committed number) gives the committed answer. Other text
  /// gives the number that it spells in the format of the stepper, or no
  /// answer for a text that is no number.
  ///
  /// - Parameters:
  ///   - text: The text of the number input.
  ///   - integer: Whether the field takes whole numbers only.
  /// - Returns: The answer.
  private func typedAnswer(_ text: String, integer: Bool) -> JSONValue? {
    if text == shownText(integer: integer) {
      return committedNumber.map { .number($0) }
    }
    if integer {
      return ValueFieldFormat<Int>.integer.parse(text, locale: locale).map { .number(Double($0)) }
    }
    return ValueFieldFormat<Double>.floatingPoint.parse(text, locale: locale).map { .number($0) }
  }

  /// The text that the number input shows for the committed number in the
  /// format of the stepper, or empty text with no committed number.
  ///
  /// - Parameter integer: Whether the field takes whole numbers only.
  /// - Returns: The text.
  private func shownText(integer: Bool) -> String {
    guard let number = committedNumber else { return Self.noAnswerText }
    guard integer else { return ValueFieldFormat<Double>.floatingPoint.format(number, locale: locale) }
    return ValueFieldFormat<Int>.integer.format(Self.wholeNumber(nearest: number), locale: locale)
  }

  /// `field` with the slots of a kit one-line input, in the edge of a kit
  /// text input. A commit finishes the edit and presses no action of the
  /// form; a commit that ends the edit shows the errors of the field
  /// (``ElicitationFieldContext/endsEdit(on:)``).
  ///
  /// - Parameter field: EditorKit's `StepperField` of the field.
  /// - Returns: The stepper field.
  private func stepperField<Value>(_ field: StepperField<Value>) -> some View {
    field
      .onEditorCommit(context.endsEdit(on:))
      .agentOneLineInput(identifier: context.controlIdentifier, placeholder: context.schema.title)
      .agentTextInputEdge()
  }

  /// The whole number nearest to `value`, or the nearest end of the range of
  /// `Int` for a value past that range.
  ///
  /// - Parameter value: The answer of an integer field.
  /// - Returns: The whole number that the integer input shows.
  static func wholeNumber(nearest value: Double) -> Int {
    let rounded = value.rounded()
    if let whole = Int(exactly: rounded) {
      return whole
    }
    return rounded < 0 ? .min : .max
  }

  /// A binding that reads the answer as a number, or `nil` for no answer,
  /// and writes a number, or no answer for `nil`.
  ///
  /// - Parameter integer: Whether the field takes whole numbers only.
  /// - Returns: The binding.
  private func numberBinding(integer: Bool) -> Binding<Double?> {
    let value = context.value
    return Binding(
      get: { value.wrappedValue?.doubleValue },
      set: { newValue in
        value.wrappedValue = newValue.map { .number(integer ? $0.rounded() : $0) }
      }
    )
  }
}

// MARK: - Toggle

/// The default view of a boolean field (plan.md §13.1).
///
/// The view shows EditorKit's `ToggleField` as a checkbox with the title of
/// the field on its trailing side (HIG Toggles, macOS: "To present a single
/// setting that can be on or off, prefer a checkbox."; "Typically, a
/// checkbox includes a title on its trailing side."). The chrome of the
/// field shows no title above the checkbox, so the title shows one time. The
/// required mark stands after the checkbox. The checkbox is clear when there
/// is no answer. Space on the focused checkbox presses it, as on each AppKit
/// control.
public struct ElicitationToggleField: View {
  /// The context of the field.
  let context: ElicitationFieldContext

  @Environment(\.editorStyle) private var editorStyle

  /// Makes a boolean field.
  ///
  /// - Parameter context: The context of the field.
  public init(context: ElicitationFieldContext) {
    self.context = context
  }

  public var body: some View {
    let value = context.value
    ElicitationFieldChrome(context: context, showsTitle: false) {
      HStack(spacing: editorStyle.spacing.xs) {
        ToggleField(
          context.schema.title,
          isOn: Binding(
            get: { value.wrappedValue?.boolValue ?? false },
            set: { value.wrappedValue = .bool($0) }
          )
        )
        .toggleFieldStyle(.checkbox)
        .accessibilityIdentifier(context.controlIdentifier)
        ElicitationRequiredMark(isRequired: context.schema.required)
      }
    }
  }
}

// MARK: - Date

/// The default view of a date field (plan.md §13.1).
///
/// The view shows EditorKit's `DateField`, with the slots of a kit one-line
/// input, in the `ui` font role of EditorKit: an input that types the
/// numeric date of the locale of the environment (and the short time, for a
/// `date-time` field), and a calendar button at its trailing edge that picks
/// the date with the system date picker. Its text view carries the control
/// identifier of the field and the title of the field as its label.
///
/// Each edit writes the date that the typed text spells to the answer, as a
/// text field writes its text, and a pick writes the picked date: `YYYY-MM-DD` for a `date` field, and an RFC 3339 time in
/// UTC for a `date-time` field. An empty input is no answer, so an optional
/// date can stay empty, and a text that is no date of the format of the field
/// is no answer, so the form shows the field as not valid. A commit finishes
/// the edit. In an ``ElicitationView``, Return and Command-Return are Send
/// Answer of the card, which is available at once when the typed date
/// completes the form, as in a one-line text field.
public struct ElicitationDateField: View {
  /// The context of the field.
  let context: ElicitationFieldContext

  @Environment(\.calendar) private var calendar
  @Environment(\.timeZone) private var timeZone
  @Environment(\.locale) private var locale

  /// The model of the text of the date input.
  @State private var inputModel = OwnModelSlot(editable: true)

  /// The answer of the last commit or pick of the date input, which
  /// EditorKit's `DateField` binds, or `nil` for none. Typing writes the
  /// answer (``typedAnswer(_:format:coding:)``), not this answer, so the edit
  /// of the field starts from the date of the focus-in, and Esc puts that
  /// date back.
  @State private var committedAnswer: JSONValue?

  /// The model of the text of the date input: the model of `slot`, with the
  /// secrecy of the answer (``ElicitationTextField/secrecy(of:)``), so a
  /// sensitive date shows bullets and keeps no undo entry.
  ///
  /// - Parameters:
  ///   - slot: The slot of the input model of the view.
  ///   - context: The context of the field.
  /// - Returns: The model.
  static func inputModel(in slot: OwnModelSlot, context: ElicitationFieldContext) -> EditorModel {
    slot.model(text: "", secrecy: ElicitationTextField.secrecy(of: context))
  }

  /// Makes a date field.
  ///
  /// - Parameter context: The context of the field.
  public init(context: ElicitationFieldContext) {
    self.context = context
    _committedAnswer = State(initialValue: context.value.wrappedValue)
  }

  public var body: some View {
    ElicitationFieldChrome(context: context) {
      if case .date(let dateTime) = context.schema.kind {
        input(dateTime: dateTime)
      }
    }
  }

  /// EditorKit's `DateField` over the answer, with the slots of a kit
  /// one-line input, in the edge of a kit text input.
  ///
  /// - Parameter dateTime: Whether the field has a time.
  /// - Returns: The input.
  private func input(dateTime: Bool) -> some View {
    let model = Self.inputModel(in: inputModel, context: context)
    let coding = ElicitationDateCoding(calendar: localCalendar, dateTime: dateTime)
    let components: DateFieldComponents = dateTime ? .dateAndTime : .date
    let selection = dateBinding(coding)
    return DateField(
      model: model, id: context.controlIdentifier, selection: selection, components: components
    )
    .onEditorCommit(context.endsEdit(on:))
    .agentOneLineInput(identifier: context.controlIdentifier, placeholder: context.schema.title)
    .agentTextInputEdge()
    .onChange(of: model.text) { _, text in
      let answer = typedAnswer(text, format: components.format, coding: coding)
      if context.value.wrappedValue != answer {
        context.value.wrappedValue = answer
      }
    }
    .onChange(of: context.value.wrappedValue) { _, answer in
      // A change of the answer from outside the input, such as a host
      // that writes the answer, is a new committed answer.
      if answer != typedAnswer(model.text, format: components.format, coding: coding) {
        committedAnswer = answer
      }
    }
  }

  /// The answer that the text of the date input gives. The text that the
  /// input shows for the committed answer (``committedAnswer``) gives the
  /// committed answer, also an answer that the input cannot show, such as a
  /// time that is no date. Other text gives the date that it spells through
  /// `coding`, or no answer for an empty text or a text that is no date.
  ///
  /// - Parameters:
  ///   - text: The text of the date input.
  ///   - format: The format of the input.
  ///   - coding: The conversion between a date and the answer.
  /// - Returns: The answer.
  private func typedAnswer(
    _ text: String, format: ValueFieldFormat<Date>, coding: ElicitationDateCoding
  ) -> JSONValue? {
    let shown = committedAnswer?.stringValue.flatMap(coding.date(from:))
    let shownText = shown.map { format.format($0, locale: locale, timeZone: timeZone) } ?? ""
    if text == shownText {
      return committedAnswer
    }
    return format.parse(text, locale: locale, timeZone: timeZone).map { .string(coding.string(from: $0)) }
  }

  /// The binding of EditorKit's `DateField`: it reads the committed answer
  /// (``committedAnswer``) as a date through `coding`, and a commit or a pick
  /// writes the text of a date, or no answer for no date, to the committed
  /// answer and to the answer.
  ///
  /// - Parameter coding: The conversion between a date and the answer.
  /// - Returns: The binding. It reads `nil` when there is no answer, or when
  ///   the answer is not a valid value.
  private func dateBinding(_ coding: ElicitationDateCoding) -> Binding<Date?> {
    let value = context.value
    return Binding(
      get: { committedAnswer?.stringValue.flatMap(coding.date(from:)) },
      set: { newValue in
        let answer = newValue.map { JSONValue.string(coding.string(from: $0)) }
        committedAnswer = answer
        value.wrappedValue = answer
      }
    )
  }

  /// The calendar of the environment, in the time zone of the environment.
  private var localCalendar: Calendar {
    var calendar = calendar
    calendar.timeZone = timeZone
    return calendar
  }
}

/// The conversion between a `Date` and the text of a date field.
struct ElicitationDateCoding {
  /// The calendar that reads and writes a `date` value.
  let calendar: Calendar
  /// Whether the field is a `date-time` field.
  let dateTime: Bool

  /// The text of `date`.
  ///
  /// - Parameter date: The date.
  /// - Returns: `YYYY-MM-DD` in ``calendar`` for a `date` field, or an
  ///   RFC 3339 time in UTC for a `date-time` field.
  func string(from date: Date) -> String {
    if dateTime {
      return date.formatted(.iso8601)
    }
    let parts = calendar.dateComponents([.year, .month, .day], from: date)
    let year = parts.year ?? 0
    let month = parts.month ?? 0
    let day = parts.day ?? 0
    return String(format: "%04d-%02d-%02d", year, month, day)
  }

  /// The date of `text`.
  ///
  /// - Parameter text: The answer text.
  /// - Returns: The date, or `nil` when the text is not a valid value.
  func date(from text: String) -> Date? {
    if dateTime {
      return ISO8601Time.date(from: text)
    }
    guard let match = text.wholeMatch(of: #/(\d{4})-(\d{2})-(\d{2})/#),
      let year = Int(match.1), let month = Int(match.2), let day = Int(match.3)
    else { return nil }
    let parts = DateComponents(year: year, month: month, day: day)
    guard parts.isValidDate(in: calendar) else { return nil }
    return calendar.date(from: parts)
  }
}

// MARK: - Single choice

/// The default view of a single-choice field (plan.md §13.1).
///
/// The view shows a radio group for up to ``radioGroupLimit`` choices, and a
/// menu for more choices.
public struct ElicitationSingleChoiceField: View {
  /// The largest number of choices that a radio group shows.
  public static let radioGroupLimit = 5

  /// The title of the menu item that removes the answer.
  static var noSelectionTitle: String { String(localized: "None", bundle: .module) }

  /// The accessibility identifier of the radio group of the field named
  /// `name`.
  ///
  /// - Parameter name: The property name of the field.
  /// - Returns: `elicitation-field-<name>-radio-group`.
  public static func radioGroupIdentifier(for name: String) -> String {
    ElicitationFieldView.identifier(for: name) + "-radio-group"
  }

  /// The accessibility identifier of the menu of the field named `name`.
  ///
  /// - Parameter name: The property name of the field.
  /// - Returns: `elicitation-field-<name>-menu`.
  public static func menuIdentifier(for name: String) -> String {
    ElicitationFieldView.identifier(for: name) + "-menu"
  }

  /// Tells whether `choices` show as a radio group.
  ///
  /// - Parameter choices: The choices of the field.
  /// - Returns: `true` for ``radioGroupLimit`` choices or fewer.
  public static func usesRadioGroup(_ choices: [ElicitationFieldSchema.Choice]) -> Bool {
    choices.count <= radioGroupLimit
  }

  /// The context of the field.
  let context: ElicitationFieldContext

  /// Makes a single-choice field.
  ///
  /// - Parameter context: The context of the field.
  public init(context: ElicitationFieldContext) {
    self.context = context
  }

  public var body: some View {
    ElicitationFieldChrome(context: context) {
      if case .singleChoice(let choices) = context.schema.kind {
        if Self.usesRadioGroup(choices) {
          radioGroup(choices)
        } else {
          menu(choices)
        }
      }
    }
  }

  /// The binding of the selected value: it reads the answer as a text, and
  /// writes a value as a JSON string, or no answer for `nil`.
  private var selectionBinding: Binding<String?> {
    let value = context.value
    return Binding<String?>(
      get: { value.wrappedValue?.stringValue },
      set: { value.wrappedValue = $0.map(JSONValue.string) }
    )
  }

  /// The radio group of the choices: EditorKit's `ChoiceField` in the radio
  /// group style of AppKit, a radio button with its title for each choice
  /// (HIG Toggles: "A radio button is a small, circular button followed by a
  /// label."). VoiceOver reads the group as a radio group, and each choice
  /// as a radio button. Each choice is also a named accessibility action of
  /// the group. The description of a choice shows as a second line under its
  /// title, and VoiceOver reads it as the hint of its radio button.
  ///
  /// The group is a command scope of its own
  /// (`elicitationChoiceCommands(name:title:values:answer:)`): Down Arrow is
  /// Select Next Option, Up Arrow is Select Previous Option, and Space is
  /// Press (`control.press`). The group has
  /// no item of no selection, so a selected choice stays selected. A click on
  /// a radio button selects it and leaves the keyboard focus where it was
  /// (``keepsFocusOnClick()``).
  ///
  /// - Parameter choices: The choices.
  /// - Returns: The group.
  private func radioGroup(_ choices: [ElicitationFieldSchema.Choice]) -> some View {
    let name = context.schema.name
    let selection = selectionBinding
    return ChoiceField(
      context.schema.title, selection: selection,
      options: choices.map { ChoiceOption(Optional($0.const), label: $0.title, description: $0.description) }
    )
    .pickerStyle(.radioGroup)
    .labelsHidden()
    .accessibilityIdentifier(Self.radioGroupIdentifier(for: name))
    .keepsFocusOnClick()
    .elicitationChoiceCommands(
      name: name, title: context.schema.title, values: choices.map(\.const), answer: selection)
  }

  /// A menu with the item of no selection and each choice: EditorKit's
  /// `ChoiceField`. The item of no selection is an option of the menu, so a
  /// person can remove the answer of an optional field. Only the menu has
  /// this item. The radio group of a field with ``radioGroupLimit`` choices
  /// or fewer has no item of no selection, as before the change to
  /// `ChoiceField`.
  ///
  /// - Parameter choices: The choices.
  /// - Returns: The menu.
  private func menu(_ choices: [ElicitationFieldSchema.Choice]) -> some View {
    ChoiceField(
      context.schema.title,
      selection: selectionBinding,
      options: [ChoiceOption(String?.none, label: Self.noSelectionTitle)]
        + choices.map { ChoiceOption(Optional($0.const), label: $0.title, description: $0.description) }
    )
    .pickerStyle(.menu)
    .labelsHidden()
    .accessibilityIdentifier(Self.menuIdentifier(for: context.schema.name))
  }
}

// MARK: - Multi choice

/// The default view of a multi-choice field (plan.md §13.1).
///
/// The view shows a check box (EditorKit's `ToggleField`) for each choice.
/// The description of a choice is data, so it shows as a second line under
/// the title of its check box, and VoiceOver reads it as the hint of the
/// check box. It is no tooltip. Space on a focused check box is Press
/// (`control.press`), which `ToggleField` binds at its own scope.
/// When the answer has `maxItems` values, each clear check box is disabled.
/// The answer keeps the order of the choices.
public struct ElicitationMultiChoiceField: View {
  /// The context of the field.
  let context: ElicitationFieldContext

  @Environment(\.editorStyle) private var editorStyle

  /// Makes a multi-choice field.
  ///
  /// - Parameter context: The context of the field.
  public init(context: ElicitationFieldContext) {
    self.context = context
  }

  /// Tells whether a further check is disabled.
  ///
  /// - Parameters:
  ///   - selectedCount: The number of selected values.
  ///   - maxItems: The largest number of selected values, or `nil`.
  /// - Returns: `true` when `selectedCount` is `maxItems` or more.
  public static func isAtLimit(selectedCount: Int, maxItems: Int?) -> Bool {
    guard let maxItems else { return false }
    return selectedCount >= maxItems
  }

  public var body: some View {
    ElicitationFieldChrome(context: context) {
      if case .multiChoice(let choices, _, let maxItems) = context.schema.kind {
        checkboxes(choices, maxItems: maxItems)
      }
    }
  }

  /// The selected values of the answer.
  private var selected: [String] {
    guard case .array(let elements)? = context.value.wrappedValue else { return [] }
    return elements.compactMap(\.stringValue)
  }

  /// A checkbox for each choice.
  ///
  /// - Parameters:
  ///   - choices: The choices.
  ///   - maxItems: The largest number of selected values, or `nil`.
  /// - Returns: The group.
  private func checkboxes(
    _ choices: [ElicitationFieldSchema.Choice],
    maxItems: Int?
  ) -> some View {
    let selected = Set(selected)
    let isAtLimit = Self.isAtLimit(selectedCount: selected.count, maxItems: maxItems)
    let name = context.schema.name
    return VStack(alignment: .leading, spacing: editorStyle.spacing.xs) {
      ForEach(choices, id: \.const) { choice in
        let isOn = selected.contains(choice.const)
        ToggleField(
          choice.title, description: choice.description,
          isOn: Binding(
            get: { isOn },
            set: { write(choice.const, isOn: $0, choices: choices) }
          )
        )
        .toggleFieldStyle(.checkbox)
        .disabled(isAtLimit && !isOn)
        .accessibilityIdentifier(
          ElicitationFieldView.choiceIdentifier(for: name, value: choice.const))
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel(context.schema.title)
    .accessibilityIdentifier(context.controlIdentifier)
  }

  /// Adds `value` to the answer or removes it, and writes the answer in the
  /// order of `choices`. When no choice stays selected, the field has no
  /// answer, because an empty list can fail `minItems` on the agent side.
  ///
  /// - Parameters:
  ///   - value: The value of the choice.
  ///   - isOn: Whether the choice is selected.
  ///   - choices: The choices of the field.
  private func write(_ value: String, isOn: Bool, choices: [ElicitationFieldSchema.Choice]) {
    var values = Set(selected)
    if isOn {
      values.insert(value)
    } else {
      values.remove(value)
    }
    let ordered = choices.map(\.const).filter(values.contains)
    context.value.wrappedValue = ordered.isEmpty ? nil : .array(ordered.map(JSONValue.string))
  }
}

#Preview("Field of each kind") {
  @Previewable @State var answers: [String: JSONValue] = [:]
  InspectorForm {
    Section {
      ForEach(PreviewFixtures.ElicitationFields.all) { field in
        ElicitationFieldView(context: PreviewFixtures.fieldContext(field, answers: $answers))
      }
    }
  }
}

#Preview("Field views") {
  @Previewable @State var answers: [String: JSONValue] = [:]
  let fields = PreviewFixtures.ElicitationFields.self
  InspectorForm {
    Section {
      ElicitationTextField(context: PreviewFixtures.fieldContext(fields.packageName, answers: $answers))
      ElicitationNumberField(context: PreviewFixtures.fieldContext(fields.retries, answers: $answers))
      ElicitationToggleField(context: PreviewFixtures.fieldContext(fields.verboseOutput, answers: $answers))
      ElicitationDateField(context: PreviewFixtures.fieldContext(fields.dueDate, answers: $answers))
      ElicitationSingleChoiceField(context: PreviewFixtures.fieldContext(fields.platform, answers: $answers))
      ElicitationMultiChoiceField(context: PreviewFixtures.fieldContext(fields.checks, answers: $answers))
    }
  }
}
