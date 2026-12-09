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
/// The chrome is one accessibility container with the identifier of the
/// field.
struct ElicitationFieldChrome<Control: View>: View {
  /// The text that VoiceOver reads for the required mark.
  static var requiredLabel: String { String(localized: "Required", bundle: .module) }

  /// The context of the field.
  let context: ElicitationFieldContext

  /// The control of the field.
  let control: Control

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.placedSecondary) private var placedSecondary

  /// Makes the chrome.
  ///
  /// - Parameters:
  ///   - context: The context of the field.
  ///   - control: The control of the field.
  init(context: ElicitationFieldContext, @ViewBuilder control: () -> Control) {
    self.context = context
    self.control = control()
  }

  var body: some View {
    let schema = context.schema
    VStack(alignment: .leading, spacing: editorStyle.spacing.xs) {
      HStack(spacing: editorStyle.spacing.xs) {
        Text(schema.title)
          .font(editorTheme.font(for: .ui, style: .headline))
        if schema.required {
          Text(verbatim: "*")
            .foregroundStyle(editorTheme.severityError)
            .accessibilityLabel(Self.requiredLabel)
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

  /// The action of Return and Command-Return in a one-line input: Submit of
  /// the nearest ``ElicitationView``, or `nil` outside a form.
  @Environment(\.elicitationReturnAction) private var returnAction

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
  /// accessibility label. Return and Command-Return in a one-line input run
  /// ``returnAction`` (`EditorSlotComposing.onFieldSubmit(_:)`): in an
  /// ``ElicitationView``, they press Submit. Esc (Cancel Edit) puts back the
  /// answer that the field had when it got the focus, and a focus loss keeps
  /// the answer. Both end the edit and press no action of the form.
  ///
  /// EditorKit holds the commit callback of the one-line input in the
  /// mounted view, not in the model, so the callback keeps no model alive
  /// after the field leaves the window: the own model of the view goes with
  /// its state, and the typing of the field leaves the window undo stack.
  ///
  /// - Parameter model: The model to edit.
  /// - Returns: A one-line field or a multi-line editor.
  @ViewBuilder
  private func input(model: EditorModel) -> some View {
    if Self.isMultiLine(context.schema.kind) {
      EditorView(model: model)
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
        .onFieldSubmit { _ in returnAction?() }
        .editorSizingMode(.intrinsic)
        .editorTextAccessibilityIdentifier(context.controlIdentifier)
        .editorTextAccessibilityLabel(context.schema.title)
    }
  }
}

// MARK: - Number

/// The default view of a number field (plan.md §13.1).
///
/// The view shows EditorKit's `SliderField` when the field has a minimum
/// below its maximum. Otherwise it shows EditorKit's `StepperField`: a
/// number input with an up and a down button beside it. An integer field
/// moves in steps of one and writes whole numbers. A step stays in the
/// bounds of the schema, but a typed number past a bound stays as typed, so
/// the validator shows the error of the bound.
///
/// The number input is EditorKit's `NumberField` in the `StepperField`,
/// with the slots of a kit one-line input, in the `ui` font role of
/// EditorKit. Its text view carries
/// the control identifier of the field and the title of the field as its
/// label. Typing changes only the text. Esc (Cancel Edit) puts back the text
/// of the focus-in. A commit (Return, a focus loss)
/// writes the number when the whole text is one number of the format of the
/// field in the locale of the environment, and shows the number again in
/// that format; other text keeps the last number. An integer field reads its
/// text with the integer format, which reads a fraction as its whole part.
/// Return and Command-Return then press Submit of the nearest
/// ``ElicitationView`` when the form is complete, as in a one-line text
/// field.
///
/// The readout beside the slider is EditorKit's `NumberText`, in the same
/// role and locale.
public struct ElicitationNumberField: View {
  /// The step of the stepper.
  public static let step: Double = 1

  /// The accessibility identifier of the readout beside the slider of the
  /// field named `name`.
  ///
  /// - Parameter name: The property name of the field.
  /// - Returns: `elicitation-field-<name>-readout`.
  static func readoutIdentifier(for name: String) -> String {
    ElicitationFieldView.identifier(for: name) + "-readout"
  }

  /// The largest width of the stepper field, in points at the default theme
  /// font.
  static let numberInputMaximumWidth: CGFloat = 160

  /// The context of the field.
  let context: ElicitationFieldContext

  @Environment(\.editorStyle) private var editorStyle
  @ThemeFontScale(.ui) private var fontScale

  /// The model of the text of the number input.
  @State private var inputModel = OwnModelSlot(editable: true)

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

  /// The action of Return and Command-Return in the number input: Submit of
  /// the nearest ``ElicitationView``, or `nil` outside a form.
  @Environment(\.elicitationReturnAction) private var returnAction

  /// Makes a number field.
  ///
  /// - Parameter context: The context of the field.
  public init(context: ElicitationFieldContext) {
    self.context = context
  }

  public var body: some View {
    ElicitationFieldChrome(context: context) {
      control
    }
  }

  /// The slider or the stepper.
  @ViewBuilder
  private var control: some View {
    if case .number(let integer, let minimum, let maximum) = context.schema.kind {
      let number = numberBinding(integer: integer, minimum: minimum)
      if let minimum, let maximum, minimum < maximum {
        HStack(spacing: editorStyle.spacing.s) {
          slider(number, range: minimum...maximum, integer: integer)
            .accessibilityIdentifier(context.controlIdentifier)
          NumberText(number.wrappedValue)
            .monospacedDigit()
            .accessibilityIdentifier(Self.readoutIdentifier(for: context.schema.name))
        }
      } else {
        stepperField(number, integer: integer, minimum: minimum, maximum: maximum)
          .frame(maxWidth: Self.numberInputMaximumWidth * fontScale)
      }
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
  /// - Parameters:
  ///   - number: The binding to the number.
  ///   - integer: Whether the field takes whole numbers only.
  ///   - minimum: The `minimum` of the schema.
  ///   - maximum: The `maximum` of the schema.
  /// - Returns: The stepper field.
  @ViewBuilder
  private func stepperField(
    _ number: Binding<Double>, integer: Bool, minimum: Double?, maximum: Double?
  ) -> some View {
    let model = Self.inputModel(in: inputModel, context: context)
    if integer {
      stepperField(
        StepperField(
          model: model, id: context.controlIdentifier,
          value: Binding(
            get: { Self.wholeNumber(nearest: number.wrappedValue) },
            set: { number.wrappedValue = Double($0) }),
          in: Self.integerStepperRange(minimum: minimum, maximum: maximum), step: Int(Self.step),
          typedValues: .keep))
    } else {
      stepperField(
        StepperField(
          model: model, id: context.controlIdentifier, value: number,
          in: Self.stepperRange(minimum: minimum, maximum: maximum), step: Self.step,
          typedValues: .keep))
    }
  }

  /// `field` with the slots of a kit one-line input, in the edge of a kit
  /// text input. Return and Command-Return run ``returnAction`` after the
  /// commit writes the value.
  ///
  /// - Parameter field: EditorKit's `StepperField` of the field.
  /// - Returns: The stepper field.
  private func stepperField<Value>(_ field: StepperField<Value>) -> some View {
    field
      .agentOneLineInput(identifier: context.controlIdentifier, placeholder: context.schema.title) { _ in
        returnAction?()
      }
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

  /// EditorKit's `SliderField` over `range`, with its title hidden: the
  /// chrome of the field shows the title.
  ///
  /// - Parameters:
  ///   - number: The binding to the number.
  ///   - range: The bounds of the field.
  ///   - integer: Whether the slider moves in steps of one.
  /// - Returns: The slider.
  private func slider(
    _ number: Binding<Double>,
    range: ClosedRange<Double>,
    integer: Bool
  ) -> some View {
    SliderField(context.schema.title, value: number, in: range, step: integer ? Self.step : nil)
      .labelsHidden()
  }

  /// A binding that reads the answer as a number and writes a number.
  ///
  /// - Parameters:
  ///   - integer: Whether the field takes whole numbers only.
  ///   - minimum: The lower bound, which the control shows when there is no
  ///     answer.
  /// - Returns: The binding.
  private func numberBinding(integer: Bool, minimum: Double?) -> Binding<Double> {
    let value = context.value
    return Binding(
      get: { value.wrappedValue?.doubleValue ?? minimum ?? 0 },
      set: { newValue in
        value.wrappedValue = .number(integer ? newValue.rounded() : newValue)
      }
    )
  }
}

// MARK: - Toggle

/// The default view of a boolean field (plan.md §13.1).
///
/// The view shows EditorKit's `ToggleField` as a switch. The switch shows
/// `false` when there is no answer.
public struct ElicitationToggleField: View {
  /// The context of the field.
  let context: ElicitationFieldContext

  /// Makes a boolean field.
  ///
  /// - Parameter context: The context of the field.
  public init(context: ElicitationFieldContext) {
    self.context = context
  }

  public var body: some View {
    let value = context.value
    ElicitationFieldChrome(context: context) {
      ToggleField(
        context.schema.title,
        isOn: Binding(
          get: { value.wrappedValue?.boolValue ?? false },
          set: { value.wrappedValue = .bool($0) }
        )
      )
      .labelsHidden()
      .toggleFieldStyle(.switch)
      .accessibilityIdentifier(context.controlIdentifier)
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
/// An empty input is no answer: a commit of the empty input removes the
/// answer, so an optional date can stay empty. A commit of a date, or a pick,
/// writes the answer: `YYYY-MM-DD` for a `date` field, and an RFC 3339 time
/// in UTC for a `date-time` field. Return and Command-Return then press
/// Submit of the nearest ``ElicitationView`` when the form is complete, as in
/// a one-line text field.
public struct ElicitationDateField: View {
  /// The context of the field.
  let context: ElicitationFieldContext

  @Environment(\.calendar) private var calendar
  @Environment(\.timeZone) private var timeZone

  /// The model of the text of the date input.
  @State private var inputModel = OwnModelSlot(editable: true)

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

  /// The action of Return and Command-Return in the date input: Submit of
  /// the nearest ``ElicitationView``, or `nil` outside a form.
  @Environment(\.elicitationReturnAction) private var returnAction

  /// Makes a date field.
  ///
  /// - Parameter context: The context of the field.
  public init(context: ElicitationFieldContext) {
    self.context = context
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
    DateField(
      model: Self.inputModel(in: inputModel, context: context), id: context.controlIdentifier,
      selection: dateBinding(ElicitationDateCoding(calendar: localCalendar, dateTime: dateTime)),
      components: dateTime ? .dateAndTime : .date
    )
    .agentOneLineInput(identifier: context.controlIdentifier, placeholder: context.schema.title) { _ in
      returnAction?()
    }
    .agentTextInputEdge()
  }

  /// A binding that reads the answer as a date through `coding`, and writes
  /// the text of a date, or no answer for no date.
  ///
  /// - Parameter coding: The conversion between a date and the answer.
  /// - Returns: The binding. It reads `nil` when there is no answer, or when
  ///   the answer is not a valid value.
  private func dateBinding(_ coding: ElicitationDateCoding) -> Binding<Date?> {
    let value = context.value
    return Binding(
      get: { value.wrappedValue?.stringValue.flatMap(coding.date(from:)) },
      set: { value.wrappedValue = $0.map { .string(coding.string(from: $0)) } }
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

  /// The accessibility value of the selected radio button.
  static var selectedValue: String { String(localized: "Selected", bundle: .module) }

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

  @Environment(\.editorStyle) private var editorStyle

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

  /// The selected value, or `nil` when there is no answer.
  private var selection: String? {
    context.value.wrappedValue?.stringValue
  }

  /// A radio button for each choice.
  ///
  /// - Parameter choices: The choices.
  /// - Returns: The group.
  private func radioGroup(_ choices: [ElicitationFieldSchema.Choice]) -> some View {
    let name = context.schema.name
    return VStack(alignment: .leading, spacing: editorStyle.spacing.xs) {
      ForEach(choices, id: \.const) { choice in
        let isSelected = selection == choice.const
        // A choice is a row whose content is the button: EditorKit's
        // `EditorPlainButton` (`style.md`, "Buttons"). It keeps its whole
        // title and draws no bezel.
        EditorPlainButton(choice.title) {
          context.value.wrappedValue = .string(choice.const)
        } label: {
          Label(
            choice.title,
            columnSymbol: isSelected ? AgentSymbol.selected : AgentSymbol.notChosen
          )
        }
        .help(choice.description ?? choice.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityValue(isSelected ? Self.selectedValue : "")
        .accessibilityIdentifier(
          ElicitationFieldView.choiceIdentifier(for: name, value: choice.const))
      }
    }
    .accessibilityElement(children: .contain)
    .accessibilityLabel(context.schema.title)
    .accessibilityIdentifier(Self.radioGroupIdentifier(for: name))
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
    let value = context.value
    return ChoiceField(
      context.schema.title,
      selection: Binding<String?>(
        get: { value.wrappedValue?.stringValue },
        set: { value.wrappedValue = $0.map(JSONValue.string) }
      ),
      options: [ChoiceOption(String?.none, label: Self.noSelectionTitle)]
        + choices.map { ChoiceOption(Optional($0.const), label: $0.title) }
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
          choice.title,
          isOn: Binding(
            get: { isOn },
            set: { write(choice.const, isOn: $0, choices: choices) }
          )
        )
        .toggleFieldStyle(.checkbox)
        .disabled(isAtLimit && !isOn)
        .help(choice.description ?? choice.title)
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
