import EditorCommands
import EditorCommandsUI
import EditorStyle
import EditorSwiftUI
import EditorTheme
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

// MARK: - Form view

/// The form of a form mode pending elicitation of a client model (plan.md
/// §3.2 "Pending requests", §13.1, §13.2).
///
/// The view makes the fields from the ACP `requestedSchema` with
/// ``ElicitationFieldSchema/normalize(from:)``. It keeps the answers, starts
/// each field at its default, and validates on each change. A field whose
/// default is not empty and not valid, for example a number above its maximum,
/// shows its errors as soon as the form appears, and the view announces them at
/// `.medium`, so the user learns why Send Answer is disabled. A field that takes
/// typed text (a text, a number or a date field) shows its errors only after
/// the person leaves it (``ElicitationFieldContext/endEdit``), and not at the
/// first typed character (HIG Text fields: "when entering an email address,
/// it’s best to validate when people switch to another field"). Another
/// field (a checkbox or a choice) shows its errors after the person changes
/// its answer. Each field shows its errors after a call of
/// ``ElicitationFooterContext/submit`` while the form is not complete. Before
/// that, its context has the validation state
/// ``FieldValidationState/satisfied``, so a required field with no default
/// shows no error on a new form. When a field shows new errors, the view
/// announces them at `.medium`. A submit attempt with a form that is
/// not complete sends nothing, shows the errors of each field, and announces
/// them at `.high` (`fieldErrorText(title:validation:locale:)`). The header
/// slot shows the question of the agent as its headline, the layout slot
/// shows the fields, and the footer slot shows Cancel, Decline, and Send
/// Answer. Send Answer is disabled until
/// ``ElicitationValidator/isComplete(values:schemas:)`` is `true`.
///
/// The form binds the commands of its card at the scope of the card, the
/// item scope `agentElicitation:<id>` that the ``RequestDeck`` gives the card
/// in an agent command scope (`elicitationCommands(card:_:)`). Send Answer
/// (`agent.submitElicitation`) is available while the form is complete: it
/// commits the in-place edit of the field that has the focus, and then sends
/// the answers. Cancel Request (`edit.cancel`) is available on each card
/// that shows a request: it dismisses the request (action `cancel`). Decline Request
/// (`agent.declineElicitation`) says no (action `decline`). The buttons of the
/// footer run the same commands, and show their keys in their tooltips. Then
/// the keymap binds the keys to the commands: Return and Command-Return are
/// Send Answer, the default action of the card
/// (`StandardRole.defaultAction`), also in a field of the card. While the form
/// is not complete, Return goes on to the default action of an enclosing
/// scope, or to the next binding. In a multi-line field, Shift-Return is
/// Insert New Line. Esc is Cancel Edit of a field while an edit is in
/// progress, and with no edit in progress it goes on to Cancel Request.
/// Decline Request has no key. A landing on the card, such as a jump, gives
/// the keyboard focus to the card, and not to a field. Out of the scope of the
/// card, or with no command system and no key router (`.commandKeyRouting()`)
/// in the window, the keys bind nothing, and the buttons run their actions
/// directly. Each answer goes to the reply method of the
/// ``PendingElicitationOwner`` that holds the elicitation:
/// `acceptElicitation(_:content:)` with the answers as ACP JSON,
/// `declineElicitation(_:)` or `cancelElicitation(_:)`. The owner removes the
/// elicitation when it resolves. The accepted content has no empty answer (see
/// `answerContent(values:)`).
///
/// Before the send of an accepted answer, the view checks the content with
/// `PendingElicitation.validationIssue(of:)`. When the agent cannot accept
/// the answer, the view does not send it. The form stays open, shows a
/// localized kit text of the issue in the element ``failureIdentifier``, and
/// announces it. A change of an answer removes the failure.
///
/// The view keeps its answers in state. Give each request its own view
/// identity, for example with `.id(request.id)`, so that a new request
/// starts with new answers.
///
/// A URL mode request has no fields. Show it with
/// ``ElicitationURLConsentView`` (plan.md §13.3).
public struct ElicitationView: View {
  /// The accessibility identifier of the form.
  public static let formIdentifier = "elicitation-form"
  /// The accessibility identifier of the default header.
  public static let headerIdentifier = "elicitation-header"
  /// The accessibility identifier of the headline of the default header: the
  /// question of the agent.
  public static let headlineIdentifier = "elicitation-headline"
  /// The start of the accessibility identifier of each field tab.
  public static let tabIdentifierPrefix = "elicitation-tab-"
  /// The accessibility identifier of the Send Answer button.
  public static let submitIdentifier = "elicitation-submit"
  /// The accessibility identifier of the Decline button.
  public static let declineIdentifier = "elicitation-decline"
  /// The accessibility identifier of the Cancel button.
  public static let cancelIdentifier = "elicitation-cancel"
  /// The accessibility identifier of the text that tells why the agent
  /// cannot accept the answer.
  public static let failureIdentifier = "elicitation-failure"

  /// The symbol of the Send Answer button, which accepts the elicitation.
  static let submitSymbol = AgentSymbol.accept
  /// The symbol of the Decline button, which rejects the elicitation.
  static let declineSymbol = AgentSymbol.reject
  /// The symbol of the Cancel button, which closes the elicitation with no
  /// answer.
  static let cancelSymbol = EditorSymbol.action(.dismiss).systemImage

  /// The accessibility identifier of the tab of the field named `name`.
  ///
  /// - Parameter name: The property name of the field.
  /// - Returns: `elicitation-tab-<name>`.
  public static func tabIdentifier(for name: String) -> String {
    AccessibilityIdentifier.make(prefix: tabIdentifierPrefix, value: name)
  }

  /// The pending elicitation that the form answers.
  let request: PendingElicitation

  /// The model that holds the elicitation.
  let owner: any PendingElicitationOwner

  /// The JSON form of the ACP `requestedSchema` of the request.
  let requestedSchema: JSONValue

  /// The fields of the request, in the order of the form.
  let fields: [ElicitationFieldSchema]

  /// The model that holds the answers. It is `@Observable`, so a command
  /// that reads the answers, such as Send Answer, redraws its buttons when an
  /// answer changes, with no new registration of the command.
  @State private var answers: ElicitationAnswers

  /// The answers, keyed by field name. A field with no answer has no key.
  private var values: [String: JSONValue] {
    get { answers.values }
    nonmutating set { answers.values = newValue }
  }

  /// The text that tells why the agent cannot accept the last submitted
  /// answer, or `nil` when there is no such failure. A change of
  /// ``values`` removes it.
  @State private var answerFailure: String?

  /// The names of the fields that show their errors before a submit attempt:
  /// each field whose default is not empty and not valid
  /// (``fieldsWithInvalidDefault(_:)``), each field of typed text that the
  /// person left, and each other field whose answer the person changed.
  @State private var errorShowingFields: Set<String>

  /// Whether the user tried to submit the form while it was not complete.
  /// After that, each field shows its errors.
  @State private var submitAttempted = false

  @Environment(\.elicitationLayoutOverride) private var layoutOverride
  @Environment(\.elicitationFooterOverride) private var footerOverride
  @Environment(\.elicitationTabThreshold) private var tabThreshold
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.announcer) private var announcer
  @Environment(\.commandSystem) private var commandSystem
  @Environment(\.commandScopePath) private var scopePath

  /// Makes the form of a pending elicitation.
  ///
  /// - Parameters:
  ///   - request: A pending elicitation of `owner`.
  ///   - owner: The model that holds the elicitation: a `SessionModel` or a
  ///     `ConnectionModel`.
  public init(request: PendingElicitation, owner: any PendingElicitationOwner) {
    self.request = request
    self.owner = owner
    let requestedSchema = Self.requestedSchema(of: request)
    self.requestedSchema = requestedSchema
    let fields = ElicitationFieldSchema.normalize(from: requestedSchema)
    self.fields = fields
    _answers = State(initialValue: ElicitationAnswers(Self.defaultValues(of: fields)))
    _errorShowingFields = State(initialValue: Self.fieldsWithInvalidDefault(fields))
  }

  /// The JSON form of the ACP `requestedSchema` of a pending elicitation.
  ///
  /// The fields and the field titles of a failure text read this value.
  ///
  /// - Parameter request: The pending elicitation.
  /// - Returns: The `requestedSchema` of a form mode elicitation, or JSON
  ///   `null` for another mode. JSON `null` gives no fields.
  static func requestedSchema(of request: PendingElicitation) -> JSONValue {
    guard case .form(let form) = request.request.mode else { return .null }
    return JSONValue.encodedOrNull(form.requestedSchema)
  }

  /// The first answers of a form.
  ///
  /// - Parameter fields: The fields of the form.
  /// - Returns: The default of each field that has one, keyed by field name.
  static func defaultValues(of fields: [ElicitationFieldSchema]) -> [String: JSONValue] {
    var values: [String: JSONValue] = [:]
    for field in fields {
      values[field.name] = field.defaultValue
    }
    return values
  }

  /// Whether the default of a field is not empty and does not pass
  /// validation, for example a number above the maximum of the field.
  ///
  /// The validation is ``ElicitationValidator/hasValidAnswer(value:against:)``.
  /// That function is also `false` for an empty answer, so this function
  /// first excludes an empty default: a required field with no default shows
  /// no error on a new form.
  ///
  /// - Parameter schema: The field.
  /// - Returns: `false` for a field with no default or with an empty default.
  static func hasInvalidDefault(_ schema: ElicitationFieldSchema) -> Bool {
    guard let value = schema.defaultValue, !ElicitationValidator.isEmpty(value) else { return false }
    return !ElicitationValidator.hasValidAnswer(value: value, against: schema)
  }

  /// The fields that show their errors as soon as the form appears.
  ///
  /// - Parameter fields: The fields of the form.
  /// - Returns: The name of each field whose default is not empty and not
  ///   valid (``hasInvalidDefault(_:)``). A required field with no default
  ///   is not in the set.
  static func fieldsWithInvalidDefault(_ fields: [ElicitationFieldSchema]) -> Set<String> {
    Set(fields.filter(hasInvalidDefault).map(\.name))
  }

  public var body: some View {
    ContentTileStack {
      ElicitationHeaderSlot(request: request)
    } body: {
      layout
      failure
      footer
    }
    .contentTile()
    .frame(maxWidth: .infinity, alignment: .leading)
    .requestCardFocus()
    // The commands of the card at the scope of the card: Cancel Request
    // (`edit.cancel`), Decline Request, and Send Answer
    // (`agent.submitElicitation`), the default action of the card
    // (`StandardRole.defaultAction`). The keymap binds Esc, Return and
    // Command-Return to them.
    .elicitationCommands(
      card: AgentScopeKind.elicitation(request.id),
      ElicitationCommandBlocks(
        canCancel: { true }, cancel: { owner.cancelElicitation(request.id) }, canDecline: { true },
        decline: { owner.declineElicitation(request.id) },
        canSubmit: { ElicitationValidator.isComplete(values: values, schemas: fields) }, submit: submit))
    .accessibilityElement(children: .contain)
    .accessibilityLabel(request.request.message)
    .accessibilityIdentifier(Self.formIdentifier)
    .accessibilityFocusTarget(Self.formIdentifier)
    .onChange(of: values) { answerFailure = nil }
    .onAppear(perform: announceInvalidDefaults)
  }

  // MARK: Slots

  /// The layout override, or the default layout.
  private var layout: some View {
    let context = ElicitationLayoutContext(
      fields: fields.map(fieldContext), tabThreshold: tabThreshold)
    return Group {
      if let layoutOverride {
        layoutOverride(context)
      } else {
        ElicitationLayout(context: context)
      }
    }
  }

  /// The text that tells why the agent cannot accept the answer, when the
  /// check before the send found a failure.
  @ViewBuilder
  private var failure: some View {
    if let answerFailure {
      Text(answerFailure)
        .font(editorTheme.font(for: .ui, style: .callout))
        .foregroundStyle(editorTheme.severityError)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier(Self.failureIdentifier)
    }
  }

  /// The footer override, or the default footer.
  @ViewBuilder
  private var footer: some View {
    let context = ElicitationFooterContext(
      canSubmit: ElicitationValidator.isComplete(values: values, schemas: fields),
      submit: { runCardCommand(.submitElicitation, else: submit) },
      decline: { runCardCommand(.declineElicitation) { owner.declineElicitation(request.id) } },
      cancel: { runCardCommand(.cancel) { owner.cancelElicitation(request.id) } }
    )
    if let footerOverride {
      footerOverride(context)
    } else {
      ElicitationFooter(context: context)
        .environment(\.elicitationCardCommandsBound, cardCommands != nil)
    }
  }

  // MARK: Answers

  /// The context of one field, with a binding to its answer.
  ///
  /// - Parameter schema: The field.
  /// - Returns: The context. Its validation state is the state that the
  ///   field shows (``shownValidation(of:)``). A write to its binding is an
  ///   edit of the user (``edit(_:to:)``), and its end of an edit shows the
  ///   errors of the field (``endEdit(of:)``).
  private func fieldContext(_ schema: ElicitationFieldSchema) -> ElicitationFieldContext {
    let name = schema.name
    let binding = Binding<JSONValue?>(
      get: { values[name] },
      set: { edit(schema, to: $0) }
    )
    return ElicitationFieldContext(
      schema: schema, value: binding, validation: shownValidation(of: schema), isSensitive: request.isSensitive,
      endEdit: { endEdit(of: schema) })
  }

  /// Whether a field of `kind` shows its errors at each change of its
  /// answer. A field that takes typed text shows them when the person leaves
  /// it, so an answer that the person is still typing shows no error.
  ///
  /// - Parameter kind: The kind of the field.
  /// - Returns: `true` for a checkbox and a choice, `false` for a text, a
  ///   number and a date field.
  static func showsErrorsAtEachChange(_ kind: ElicitationFieldSchema.Kind) -> Bool {
    switch kind {
    case .text, .number, .date: false
    case .boolean, .singleChoice, .multiChoice: true
    }
  }

  /// The validation state that a field shows.
  ///
  /// - Parameter schema: The field.
  /// - Returns: The state of the current answer when the default of the
  ///   field is not empty and not valid, when the field shows its errors
  ///   after a change or after the person left it, or when the user tried
  ///   to submit the form, else
  ///   ``FieldValidationState/satisfied``.
  private func shownValidation(of schema: ElicitationFieldSchema) -> FieldValidationState {
    guard submitAttempted || errorShowingFields.contains(schema.name) else { return .satisfied }
    return ElicitationValidator.validate(values[schema.name], against: schema)
  }

  /// Keeps a new answer that the user gave to a field.
  ///
  /// A write of the current answer changes nothing. Another answer of a
  /// checkbox or a choice makes the field show its errors
  /// (``showsErrorsAtEachChange(_:)``). A field of typed text shows them when
  /// the person leaves it (``endEdit(of:)``).
  ///
  /// - Parameters:
  ///   - schema: The field.
  ///   - answer: The new answer, or `nil` for no answer.
  private func edit(_ schema: ElicitationFieldSchema, to answer: JSONValue?) {
    guard values[schema.name] != answer else { return }
    let shownBefore = shownValidation(of: schema)
    values[schema.name] = answer
    guard Self.showsErrorsAtEachChange(schema.kind) else { return }
    showErrors(of: schema, answer: answer, shownBefore: shownBefore)
  }

  /// Shows the errors of a field that the person left.
  ///
  /// - Parameter schema: The field.
  private func endEdit(of schema: ElicitationFieldSchema) {
    showErrors(of: schema, answer: values[schema.name], shownBefore: shownValidation(of: schema))
  }

  /// Makes a field show its errors. When the field then shows errors that it
  /// did not show before, the view announces them at `.medium`.
  ///
  /// - Parameters:
  ///   - schema: The field.
  ///   - answer: The current answer of the field.
  ///   - shownBefore: The validation state that the field showed before.
  private func showErrors(
    of schema: ElicitationFieldSchema, answer: JSONValue?, shownBefore: FieldValidationState
  ) {
    errorShowingFields.insert(schema.name)
    let shownAfter = ElicitationValidator.validate(answer, against: schema)
    guard !shownAfter.isSatisfied, shownAfter != shownBefore else { return }
    announcer.announce(Self.fieldErrorText(title: schema.title, validation: shownAfter), priority: .medium)
  }

  /// The text that announces the errors of one field.
  ///
  /// - Parameters:
  ///   - title: The title of the field.
  ///   - validation: The validation state of the answer of the field.
  ///   - locale: The locale of the text.
  /// - Returns: "“<title>”: " and the messages of `validation` as a run of
  ///   sentences (``ChainText/sentences(_:locale:)``).
  static func fieldErrorText(
    title: String, validation: FieldValidationState, locale: Locale = .autoupdatingCurrent
  ) -> String {
    let messages = ChainText.sentences(validation.errors, locale: locale)
    return String(localized: "“\(title)”: \(messages)", bundle: .module, locale: locale)
  }

  /// Shows the errors of each field after a submit attempt with a form that
  /// is not complete, and announces them at `.high` in the order of the form.
  private func showErrorsOfIncompleteForm() {
    submitAttempted = true
    announcer.announce(errorText(of: fields), priority: .high)
  }

  /// Announces at `.medium` the errors of each field whose default is not
  /// empty and not valid, in the order of the form, when the form appears.
  /// These fields show their errors at once, so the user learns why Send Answer
  /// is disabled. A form with no such field announces nothing.
  private func announceInvalidDefaults() {
    let text = errorText(of: fields.filter(Self.hasInvalidDefault))
    guard !text.isEmpty else { return }
    announcer.announce(text, priority: .medium)
  }

  /// The text that announces the errors of some fields.
  ///
  /// - Parameter schemas: The fields, in the order of the form.
  /// - Returns: The ``fieldErrorText(title:validation:locale:)`` of the
  ///   current answer of each field that does not pass validation, as a run
  ///   of sentences (``ChainText/sentences(_:locale:)``), or an empty text
  ///   when each field passes.
  private func errorText(of schemas: [ElicitationFieldSchema]) -> String {
    let texts = schemas.compactMap { schema -> String? in
      let validation = ElicitationValidator.validate(values[schema.name], against: schema)
      return validation.isSatisfied ? nil : Self.fieldErrorText(title: schema.title, validation: validation)
    }
    return ChainText.sentences(texts, locale: .autoupdatingCurrent)
  }

  /// The content of an accepted form.
  ///
  /// The content has no empty answer: no JSON `null`, no empty string, and
  /// no empty array. The agent validates each key of the content against its
  /// property, so an empty optional answer can fail a constraint such as
  /// `minLength`. The agent also cannot decode JSON `null`, and then cancels
  /// the full answer. `false` and `0` are answers, so they stay.
  ///
  /// - Parameter values: The answers, keyed by field name.
  /// - Returns: The answers that are not empty, keyed by field name.
  static func answerContent(values: [String: JSONValue]) -> [String: JSONValue] {
    values.filter { !ElicitationValidator.isEmpty($0.value) }
  }

  /// The text that the form shows and announces when the agent cannot
  /// accept the answer.
  ///
  /// The text is a localized kit text, not the English `failureText` of the
  /// issue. The rule is ``ElicitationValidator/message(for:)``, so a rule
  /// that the field check also has gives the sentence of the field check.
  /// The field is the `title` of its property, or the field name when the
  /// property has no title.
  ///
  /// - Parameters:
  ///   - issue: The issue of `PendingElicitation.validationIssue(of:)`.
  ///   - requestedSchema: The JSON form of the ACP `requestedSchema`.
  /// - Returns: "The agent cannot accept the answer for “<field>”: " and the
  ///   rule, or "The agent cannot accept this answer: " and the rule when
  ///   the issue has no field.
  static func failureText(
    for issue: PendingElicitation.ValidationIssue,
    requestedSchema: JSONValue
  ) -> String {
    let rule = ElicitationValidator.message(for: issue.kind)
    guard let field = issue.field else {
      return String(localized: "The agent cannot accept this answer: \(rule)", bundle: .module)
    }
    let title = ElicitationFieldSchema.title(ofProperty: field, in: requestedSchema)
    return String(localized: "The agent cannot accept the answer for “\(title)”: \(rule)", bundle: .module)
  }

  /// Sends the answers when each field passes validation and the check
  /// before the send finds no failure.
  ///
  /// When a field does not pass validation, the view sends nothing. It shows
  /// the errors of each field and announces them
  /// (``showErrorsOfIncompleteForm()``). The default footer disables Send Answer
  /// in that state, so only a custom footer that keeps its Send Answer button enabled
  /// calls this function then.
  ///
  /// The check before the send is `PendingElicitation.validationIssue(of:)`:
  /// the rules of the agent (FoundationModelsExtras) on the same content
  /// that the view sends. When it finds an issue, the view does not send.
  /// The form stays open, shows the kit text of the issue
  /// (``failureText(for:requestedSchema:)``), and announces it at `.high`.
  ///
  /// The check cannot examine each answer. When FoundationModelsExtras
  /// cannot decode the schema, for example because a property has a type
  /// that Extras does not know, the check gives `nil` ("cannot check"). The
  /// view then sends, and the agent judges the answer. Thus a required
  /// property of such a type is not caught before the send.
  private func submit() {
    guard ElicitationValidator.isComplete(values: values, schemas: fields) else {
      showErrorsOfIncompleteForm()
      return
    }
    let content = JSONValue.object(Self.answerContent(values: values))
    if let issue = request.validationIssue(of: content) {
      let text = Self.failureText(for: issue, requestedSchema: requestedSchema)
      answerFailure = text
      announcer.announce(text, priority: .high)
      return
    }
    owner.acceptElicitation(request.id, content: content)
    if request.isSensitive {
      // A sensitive answer stays in no state of the view after the send.
      values = [:]
    }
  }

  /// The command system and the path of the scope of the card, while the
  /// commands of the card are bound there: the nearest enclosing scope is
  /// the scope of the card (``RequestCardScope``). `nil` otherwise.
  private var cardCommands: (system: CommandSystem, path: FocusPath)? {
    guard let commandSystem, let scopePath,
      RequestCardScope.isOwn(scopePath, card: AgentScopeKind.elicitation(request.id))
    else { return nil }
    return (commandSystem, scopePath)
  }

  /// Runs the command `id` of the card at the scope of the card. When the
  /// commands of the card are not bound, or the command does not run, such
  /// as Send Answer of a form that is not complete, runs `fallback`.
  ///
  /// - Parameters:
  ///   - id: The command of the card.
  ///   - fallback: The action of a card with no bound command.
  private func runCardCommand(_ id: CommandID, else fallback: () -> Void) {
    if let cardCommands, cardCommands.system.registry.perform(id, at: cardCommands.path) { return }
    fallback()
  }
}

// MARK: - Header

/// The default header of an elicitation card (plan.md §13.1, §13.4).
///
/// The headline is the message of the pending elicitation: the question of
/// the agent (identifier ``ElicitationView/headlineIdentifier``; HIG Alerts:
/// "Write a title that clearly and succinctly describes the situation."). The
/// card has the message as its accessibility label.
///
/// Below the headline, the header shows the "who asks" line, which names who
/// asks for the input (identifier ``ElicitationView/whoAsksIdentifier``): the root label,
/// the `agentPath` and the `source` of the pending elicitation, for example
/// "root › planner › reviewer · runCode". The text is
/// ``whoAsks(agentPath:source:rootLabel:locale:)``, and VoiceOver reads the line as
/// one element with the label of
/// ``whoAsksAccessibilityLabel(agentPath:source:rootLabel:locale:)``, for example
/// "Asked by root, planner, reviewer, from runCode". The root label is the
/// ``SwiftUI/EnvironmentValues/elicitationRootAgentLabel`` environment value.
/// A request with an empty `agentPath` and no `source` shows no line.
///
/// ``ElicitationView`` and ``ElicitationURLConsentView`` show this header when
/// the environment has no header override (``SwiftUI/View/elicitationHeader(_:)``),
/// so the line shows on form cards, on URL cards and on waiting cards.
public struct ElicitationHeader: View {
  /// The symbol of the header.
  static let symbol = AgentSymbol.question

  /// The name of the server of a request. An elicitation over ACP comes from
  /// the agent. A URL card names it when the URL has no host.
  public static let agentServer = String(localized: "The agent", bundle: .module)

  /// The pending elicitation of the card.
  let request: PendingElicitation

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme

  /// Makes the default header.
  ///
  /// - Parameter request: The pending elicitation of the card.
  public init(request: PendingElicitation) {
    self.request = request
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: editorStyle.spacing.xs) {
      Label(request.request.message, columnSymbol: Self.symbol)
        .font(editorTheme.font(for: .ui, style: .headline))
        .accessibilityIdentifier(ElicitationView.headlineIdentifier)
      ElicitationWhoAsksLine(agentPath: request.agentPath, source: request.source)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .contain)
    .accessibilityIdentifier(ElicitationView.headerIdentifier)
  }
}

/// The header slot of an elicitation card: the
/// ``SwiftUI/EnvironmentValues/elicitationHeaderOverride`` when the
/// environment has one, else ``ElicitationHeader``.
///
/// ``ElicitationView`` and ``ElicitationURLConsentView`` show this slot. Thus
/// one override replaces the header of a form card and of a URL card, in the
/// consent state and in the waiting state.
struct ElicitationHeaderSlot: View {
  /// The pending elicitation of the card.
  let request: PendingElicitation

  /// The header override of the app, or `nil`.
  @Environment(\.elicitationHeaderOverride) private var headerOverride

  var body: some View {
    if let headerOverride {
      headerOverride(request)
    } else {
      ElicitationHeader(request: request)
    }
  }
}

// MARK: - Footer

/// The data that the kit gives to the footer slot of an elicitation form
/// (plan.md §13.1, §13.2).
///
/// A custom footer must offer the three actions (plan.md §13.4).
public struct ElicitationFooterContext {
  /// Whether each field passes validation. Enable Send Answer only when this is
  /// `true`.
  public let canSubmit: Bool

  /// Accepts the elicitation with the answers. When ``canSubmit`` is
  /// `false`, the call sends nothing: each field shows its errors, and
  /// VoiceOver announces them. When the agent cannot accept the answers, the
  /// call does not send them, and the form shows the failure.
  public let submit: @MainActor () -> Void

  /// Declines the elicitation.
  public let decline: @MainActor () -> Void

  /// Cancels the elicitation.
  public let cancel: @MainActor () -> Void

  /// Makes a footer context.
  ///
  /// - Parameters:
  ///   - canSubmit: Whether each field passes validation.
  ///   - submit: The function that sends the answers.
  ///   - decline: The function that declines the request.
  ///   - cancel: The function that cancels the request.
  public init(
    canSubmit: Bool,
    submit: @escaping @MainActor () -> Void,
    decline: @escaping @MainActor () -> Void,
    cancel: @escaping @MainActor () -> Void
  ) {
    self.canSubmit = canSubmit
    self.submit = submit
    self.decline = decline
    self.cancel = cancel
  }
}

/// The default footer of an elicitation form (plan.md §13.1).
///
/// The footer shows Cancel, Decline, and Send Answer: three buttons for the
/// three answers of an MCP elicitation (cancel, decline, accept). The title
/// of the positive button says the result (HIG Alerts: "Aim for a one- or
/// two-word title that describes the result of selecting the button."), and
/// Cancel keeps its title (HIG Alerts: "Always use “Cancel” to title a button
/// that cancels the alert’s action."). Send Answer is the primary action,
/// and it is disabled until each field passes validation. It stays last in the
/// row. In the scope of its card (``ElicitationView``), each button is the
/// button of a command of the card (EditorKit `EditorButton(command:)`):
/// Cancel runs Cancel Request (`edit.cancel`), Decline runs Decline Request
/// (`agent.declineElicitation`), and Send Answer runs the command of the same
/// name (`agent.submitElicitation`), the default action of the form
/// (`StandardRole.defaultAction`). The registry gives each button its enabled
/// state, and a tooltip with the full title of the command and its key. Out of
/// that scope, each button runs the action of the context. Each button is an
/// EditorKit `EditorButton`: Cancel and Decline in the system style of their
/// place, and Send Answer in the action look, which is the glass style in
/// content and the bordered style on the glass of a ``RequestDeck`` in a bar
/// of floating controls. Send Answer has no prominent style, because the
/// accent is only for the selection and the focus (card ^k06v4gt). A button
/// with too little room hides its caption and keeps its symbol, with its name
/// as its label and its tooltip.
public struct ElicitationFooter: View {
  /// The context of the footer.
  let context: ElicitationFooterContext

  @Environment(\.editorStyle) private var editorStyle

  /// Whether the commands of the card are bound at the enclosing scope.
  @Environment(\.elicitationCardCommandsBound) private var commandsBound

  /// Makes the default footer.
  ///
  /// - Parameter context: The context of the footer.
  public init(context: ElicitationFooterContext) {
    self.context = context
  }

  public var body: some View {
    HStack(spacing: editorStyle.spacing.s) {
      Spacer(minLength: 0)
      if commandsBound {
        commandButtons
      } else {
        actionButtons
      }
    }
  }

  /// The buttons of the commands of the card, which the registry presents.
  @ViewBuilder private var commandButtons: some View {
    EditorButton(command: .cancel, role: .cancel)
      .accessibilityIdentifier(ElicitationView.cancelIdentifier)
    EditorButton(command: .declineElicitation)
      .accessibilityIdentifier(ElicitationView.declineIdentifier)
    EditorButton(command: .submitElicitation, look: .action)
      .accessibilityIdentifier(ElicitationView.submitIdentifier)
  }

  /// The buttons that run the actions of the context, out of the scope of a
  /// card.
  @ViewBuilder private var actionButtons: some View {
    EditorButton(
      ElicitationCardCommand.cancelButtonTitle, systemImage: ElicitationView.cancelSymbol,
      role: .cancel
    ) { context.cancel() }
      .accessibilityIdentifier(ElicitationView.cancelIdentifier)
    EditorButton(
      ElicitationCardCommand.declineButtonTitle, systemImage: ElicitationView.declineSymbol
    ) { context.decline() }
      .accessibilityIdentifier(ElicitationView.declineIdentifier)
    EditorButton(
      ElicitationCardCommand.submitTitle, systemImage: ElicitationView.submitSymbol, look: .action
    ) { context.submit() }
      .disabled(!context.canSubmit)
      .accessibilityIdentifier(ElicitationView.submitIdentifier)
  }
}

// MARK: - Slots

/// A function that makes the header of an elicitation card: a form card or a
/// URL card.
public typealias ElicitationHeaderRenderer = @MainActor (PendingElicitation) -> AnyView

/// A function that makes the footer of an elicitation form.
public typealias ElicitationFooterRenderer = @MainActor (ElicitationFooterContext) -> AnyView

extension EnvironmentValues {
  /// The override of the header of each elicitation card, or `nil` for
  /// ``ElicitationHeader``.
  ///
  /// ``ElicitationView`` and ``ElicitationURLConsentView`` read this value.
  /// The override replaces the header of the form card, and the header of the
  /// URL card in the consent state and in the waiting state.
  @Entry public var elicitationHeaderOverride: ElicitationHeaderRenderer? = nil

  /// The override of the footer of an elicitation form, or `nil` for
  /// ``ElicitationFooter``.
  @Entry public var elicitationFooterOverride: ElicitationFooterRenderer? = nil

  /// Whether the commands of the nearest ``ElicitationView`` are bound at the
  /// scope of its card, so its default footer shows the buttons of the
  /// commands.
  @Entry var elicitationCardCommandsBound: Bool = false
}

extension View {
  /// Replaces the header of each elicitation card in this view: the form card
  /// of ``ElicitationView``, and the URL card of ``ElicitationURLConsentView``
  /// in the consent state and in the waiting state.
  ///
  /// A custom header must name the server of the request (plan.md §13.4).
  ///
  /// A custom header replaces the "who asks" line of ``ElicitationHeader``.
  /// To show the same line, give `agentPath` and `source` of the pending
  /// elicitation and the
  /// ``SwiftUI/EnvironmentValues/elicitationRootAgentLabel`` environment
  /// value to ``ElicitationHeader/whoAsks(agentPath:source:rootLabel:locale:)`` and
  /// ``ElicitationHeader/whoAsksAccessibilityLabel(agentPath:source:rootLabel:locale:)``.
  ///
  /// - Parameter content: The function that makes the header from the
  ///   pending elicitation of the card.
  /// - Returns: A view that gives the override to its subtree.
  public func elicitationHeader<Content: View>(
    @ViewBuilder _ content: @escaping @MainActor (PendingElicitation) -> Content
  ) -> some View {
    environment(\.elicitationHeaderOverride) { pending in AnyView(content(pending)) }
  }

  /// Replaces the footer of each elicitation form in this view.
  ///
  /// A custom footer must offer Send Answer, Decline, and Cancel (plan.md
  /// §13.4).
  ///
  /// - Parameter content: The function that makes the footer.
  /// - Returns: A view that gives the override to its subtree.
  public func elicitationFooter<Content: View>(
    @ViewBuilder _ content: @escaping @MainActor (ElicitationFooterContext) -> Content
  ) -> some View {
    environment(\.elicitationFooterOverride) { context in AnyView(content(context)) }
  }
}

#Preview("Form") {
  let session = PreviewFixtures.elicitationSession
  if let request = session.pendingElicitations.first {
    ElicitationView(request: request, owner: session)
  }
}

#Preview("Form header") {
  if let request = PreviewFixtures.elicitationSession.pendingElicitations.first {
    ElicitationHeader(request: request)
  }
}

#Preview("Form footer") {
  ElicitationFooter(context: ElicitationFooterContext(canSubmit: true, submit: {}, decline: {}, cancel: {}))
}

/// The answers of an ``ElicitationView``, keyed by field name. A field with no
/// answer has no key.
///
/// The model is `@Observable`. The availability of Send Answer reads it, so a
/// command button of the card follows a change of an answer by itself
/// (EditorKit `CommandSystem.availabilityChanged(at:)`: the preferred kind).
@MainActor @Observable
final class ElicitationAnswers {
  /// The answers.
  var values: [String: JSONValue]

  /// Makes the model.
  ///
  /// - Parameter values: The first answers.
  init(_ values: [String: JSONValue]) {
    self.values = values
  }
}
