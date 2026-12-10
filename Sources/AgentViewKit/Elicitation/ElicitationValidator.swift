import Foundation
import FoundationModelsACP
import FoundationModelsACPClient

/// The validation result of one elicitation field (plan.md §13.1, §13.2).
///
/// A field view shows ``errors``. `ElicitationView` enables Send Answer only
/// when each field ``isSatisfied``.
public nonisolated struct FieldValidationState: Sendable, Hashable {
  /// The messages for each failed constraint, in the order of the checks.
  public var errors: [String]

  /// Whether the answer passes each constraint. This is `true` when
  /// ``errors`` is empty.
  public var isSatisfied: Bool { errors.isEmpty }

  /// Makes a validation state.
  ///
  /// - Parameter errors: The messages for each failed constraint.
  public init(errors: [String]) {
    self.errors = errors
  }

  /// The state of an answer that passes each constraint.
  public static let satisfied = FieldValidationState(errors: [])
}

/// The local validation of elicitation answers (plan.md §13.1).
///
/// The kit validates before it sends an answer (plan.md §13.4). The functions
/// are pure, so a view can call them on each change.
public nonisolated enum ElicitationValidator {
  /// Validates one answer against its field schema.
  ///
  /// An answer that is missing, JSON `null`, an empty string, or an empty
  /// array is empty. An empty answer fails only when the field is required.
  /// The other constraints do not apply to an empty answer. `false` is not
  /// empty.
  ///
  /// The `minLength`, `maxLength` and `pattern` checks follow JSON Schema,
  /// with the functions of `PendingElicitation` that the check at Send Answer
  /// also uses. `minLength` and `maxLength` count Unicode code points, so
  /// `"e\u{301}"` has the length 2 and `"👍"` has the length 1. A `pattern`
  /// is an ECMA-262 regular expression. The check is a search and is not
  /// anchored, so a match in a part of the text passes. A pattern that does
  /// not compile fails the field. A
  /// ``ElicitationFieldSchema/TextFormat/unknown(_:)`` format is ignored, as
  /// ACP v2 tells a client to do.
  ///
  /// Some rules are not the same as the check at Send Answer
  /// (`PendingElicitation.validationIssue(of:)`). The `date-time` check
  /// accepts `t`, `z` and the second 60. The `uri` check needs an RFC 3986
  /// scheme. An empty string and an empty array are no answer. The check at
  /// Send Answer stops an answer that it refuses.
  ///
  /// - Parameters:
  ///   - value: The answer, or `nil` when there is no answer.
  ///   - schema: The field schema.
  /// - Returns: The validation state, with one message for each failed
  ///   constraint.
  public static func validate(
    _ value: JSONValue?,
    against schema: ElicitationFieldSchema
  ) -> FieldValidationState {
    guard let value, !isEmpty(value) else {
      return schema.required ? FieldValidationState(errors: [Message.required]) : .satisfied
    }
    return FieldValidationState(errors: errors(for: value, kind: schema.kind))
  }

  /// Tells whether each field of a form passes validation.
  ///
  /// - Parameters:
  ///   - values: The answers, keyed by ``ElicitationFieldSchema/name``.
  ///   - schemas: The field schemas.
  /// - Returns: `true` when each field is satisfied.
  public static func isComplete(
    values: [String: JSONValue],
    schemas: [ElicitationFieldSchema]
  ) -> Bool {
    schemas.allSatisfy { validate(values[$0.name], against: $0).isSatisfied }
  }

  /// Tells whether a field has an answer that passes validation.
  ///
  /// The tab of a field shows the answered mark when this is `true`
  /// (plan.md §13.1).
  ///
  /// - Parameters:
  ///   - value: The answer, or `nil` when there is no answer.
  ///   - schema: The field schema.
  /// - Returns: `true` when the answer is not empty and passes each
  ///   constraint of the field kind.
  public static func hasValidAnswer(
    value: JSONValue?,
    against schema: ElicitationFieldSchema
  ) -> Bool {
    guard let value, !isEmpty(value) else { return false }
    return errors(for: value, kind: schema.kind).isEmpty
  }

  // MARK: - Checks

  /// Tells whether an answer is empty.
  ///
  /// JSON `null`, an empty string, and an empty array are empty. `false`
  /// and `0` are not empty. The validation and the content of an accepted
  /// form use this one rule.
  ///
  /// - Parameter value: The answer.
  /// - Returns: `true` when the answer is empty.
  static func isEmpty(_ value: JSONValue) -> Bool {
    switch value {
    case .null: true
    case .string(let text): text.isEmpty
    case .array(let elements): elements.isEmpty
    case .bool, .number, .object: false
    }
  }

  /// The messages for each constraint of `kind` that `value` fails.
  ///
  /// - Parameters:
  ///   - value: An answer that is not empty.
  ///   - kind: The kind of the field.
  /// - Returns: The messages, in the order of the checks.
  private static func errors(for value: JSONValue, kind: ElicitationFieldSchema.Kind) -> [String] {
    switch kind {
    case .text(let minLength, let maxLength, let pattern, let format):
      guard let text = value.stringValue else { return [Message.notText] }
      return textErrors(
        text, minLength: minLength, maxLength: maxLength, pattern: pattern, format: format)
    case .date(let dateTime):
      guard let text = value.stringValue else { return [Message.notText] }
      if dateTime {
        return RFC3339.isDateTime(text) ? [] : [Message.notDateTime]
      }
      return RFC3339.isFullDate(text) ? [] : [Message.notDate]
    case .number(let integer, let minimum, let maximum):
      return numberErrors(value, integer: integer, minimum: minimum, maximum: maximum)
    case .boolean:
      return value.boolValue == nil ? [Message.notBoolean] : []
    case .singleChoice(let choices):
      guard let text = value.stringValue, choices.contains(where: { $0.const == text }) else {
        return [Message.notAChoice]
      }
      return []
    case .multiChoice(let choices, let minItems, let maxItems):
      return multiChoiceErrors(value, choices: choices, minItems: minItems, maxItems: maxItems)
    }
  }

  /// The messages for each text constraint that `text` fails.
  private static func textErrors(
    _ text: String,
    minLength: Int?,
    maxLength: Int?,
    pattern: String?,
    format: ElicitationFieldSchema.TextFormat?
  ) -> [String] {
    var errors: [String] = []
    let length = PendingElicitation.codePointLength(text)
    if let minLength, length < minLength {
      errors.append(Message.tooShort(minLength))
    }
    if let maxLength, length > maxLength {
      errors.append(Message.tooLong(maxLength))
    }
    if let pattern, let patternError = patternError(text, pattern: pattern) {
      errors.append(patternError)
    }
    switch format {
    case .email where !isEmailAddress(text):
      errors.append(Message.notEmail)
    case .uri where !isURI(text):
      errors.append(Message.notURI)
    default:
      break
    }
    return errors
  }

  /// The messages for each number constraint that `value` fails.
  private static func numberErrors(
    _ value: JSONValue,
    integer: Bool,
    minimum: Double?,
    maximum: Double?
  ) -> [String] {
    guard let number = value.doubleValue, number.isFinite else { return [Message.notNumber] }
    var errors: [String] = []
    if integer, value.intValue == nil {
      errors.append(Message.notInteger)
    }
    if let minimum, number < minimum {
      errors.append(Message.belowMinimum(minimum))
    }
    if let maximum, number > maximum {
      errors.append(Message.aboveMaximum(maximum))
    }
    return errors
  }

  /// The messages for each multi-choice constraint that `value` fails.
  private static func multiChoiceErrors(
    _ value: JSONValue,
    choices: [ElicitationFieldSchema.Choice],
    minItems: Int?,
    maxItems: Int?
  ) -> [String] {
    guard case .array(let elements) = value else { return [Message.notAList] }
    var errors: [String] = []
    let values = Set(choices.map(\.const))
    let allAreChoices = elements.allSatisfy { element in
      element.stringValue.map(values.contains) ?? false
    }
    if !allAreChoices {
      errors.append(Message.itemNotAChoice)
    }
    if let minItems, elements.count < minItems {
      errors.append(Message.tooFewItems(minItems))
    }
    if let maxItems, elements.count > maxItems {
      errors.append(Message.tooManyItems(maxItems))
    }
    return errors
  }

  /// The message for the `pattern` constraint that `text` fails.
  ///
  /// The check is the ECMA-262 search of
  /// `PendingElicitation.patternMatches(_:pattern:)`, with the rules of the
  /// check at Send Answer. The search is not anchored, so a match in a part
  /// of `text` passes. A full-text match needs `^` and `$` in the pattern.
  ///
  /// - Parameters:
  ///   - text: An answer that is not empty.
  ///   - pattern: The `pattern` of the field.
  /// - Returns: `nil` when `text` has a match, the mismatch message when it
  ///   has no match, and the incorrect-pattern message when `pattern` does
  ///   not compile.
  private static func patternError(_ text: String, pattern: String) -> String? {
    switch PendingElicitation.patternMatches(text, pattern: pattern) {
    case true?: nil
    case false?: Message.patternMismatch
    case nil: Message.patternNotCorrect
    }
  }

  /// Tells whether `text` has the form `local@domain.tld`, with no space.
  private static func isEmailAddress(_ text: String) -> Bool {
    text.wholeMatch(of: #/[^\s@]+@[^\s@]+\.[^\s@]+/#) != nil
  }

  /// Tells whether `text` is a URI with an RFC 3986 scheme.
  private static func isURI(_ text: String) -> Bool {
    guard text.prefixMatch(of: #/[A-Za-z][A-Za-z0-9+.\-]*:/#) != nil else { return false }
    return URL(string: text, encodingInvalidCharacters: false) != nil
  }

  // MARK: - Issues at Send Answer

  /// The message for a rule that the check at Send Answer found
  /// (`PendingElicitation.validationIssue(of:)`).
  ///
  /// A rule that the field check also has gives the same message as the
  /// field check. Thus the user sees one sentence for one rule, from the
  /// field and from Send Answer.
  ///
  /// - Parameter kind: The rule that the answer breaks.
  /// - Returns: The localized message, with no field name.
  static func message(for kind: PendingElicitation.ValidationIssue.Kind) -> String {
    switch kind {
    case .requiredFieldMissing: Message.required
    case .fieldNotInSchema: Message.notInForm
    case .wrongType(let expected): message(forExpected: expected)
    case .tooShort(let minLength): Message.tooShort(minLength)
    case .tooLong(let maxLength): Message.tooLong(maxLength)
    case .patternMismatch: Message.patternMismatch
    case .invalidPattern: Message.patternNotCorrect
    case .invalidFormat(let format): message(forFormat: format)
    case .belowMinimum(let minimum): Message.belowMinimum(minimum)
    case .aboveMaximum(let maximum): Message.aboveMaximum(maximum)
    case .valueNotAllowed: Message.notAChoice
    case .itemNotAllowed: Message.itemNotAChoice
    case .tooFewItems(let minItems): Message.tooFewItems(minItems)
    case .tooManyItems(let maxItems): Message.tooManyItems(maxItems)
    }
  }

  /// The message for a value that does not have the type of its field.
  ///
  /// - Parameter expected: The type of value that the field takes.
  /// - Returns: The message of the field check for the same type.
  private static func message(
    forExpected expected: PendingElicitation.ValidationIssue.ExpectedValue
  ) -> String {
    switch expected {
    case .string: Message.notText
    case .number: Message.notNumber
    case .wholeNumber: Message.notInteger
    case .boolean: Message.notBoolean
    case .stringList: Message.notAList
    }
  }

  /// The message for a string that does not have the format of its field.
  ///
  /// - Parameter format: The `format` of the field.
  /// - Returns: The message of the field check for the same format.
  private static func message(
    forFormat format: PendingElicitation.ValidationIssue.StringFormat
  ) -> String {
    switch format {
    case .email: Message.notEmail
    case .uri: Message.notURI
    case .date: Message.notDate
    case .dateTime: Message.notDateTime
    }
  }

  // MARK: - Messages

  /// The validation messages, in the style of Apple's text for people: the
  /// HIG Writing page and the Apple Style Guide.
  ///
  /// - A field that must have an answer says "Required", the word of HIG
  ///   Entering data ("make sure people understand that they must provide the
  ///   required data").
  /// - Each other message tells how to correct the answer: HIG Writing
  ///   ("instruct people how to enter the information correctly"; "Avoid
  ///   robotic error messages"). A typed answer takes "Enter" (Apple Style
  ///   Guide, "enter": "Use enter, not type, to describe inputting text-based
  ///   information"). A choice or a checkbox takes "Select".
  /// - An example shows the form of an answer, as HIG Writing shows one in
  ///   hint text ("name@example.com").
  /// - A web address is a "web address", not a URI (Apple Style Guide, "URL":
  ///   "In most user materials, use internet address or web address, not
  ///   URL"). A date names no standard, such as RFC 3339: the field takes the
  ///   date in the format of the locale.
  ///
  /// Each message is a localized string of the string catalog of the kit
  /// (`bundle: .module`). A message with a count or a bound is a format string
  /// with the value as an argument.
  private enum Message {
    static let required = String(localized: "Required", bundle: .module)
    static let notText = String(localized: "Enter text.", bundle: .module)
    static let notEmail = String(localized: "Enter an email address, like name@example.com.", bundle: .module)
    static let notURI = String(localized: "Enter a web address, like https://example.com.", bundle: .module)
    static let patternMismatch = String(
      localized: "Enter text in the format that this field asks for.", bundle: .module)
    static let patternNotCorrect = String(
      localized: "The agent gave this field a format that can’t be checked.", bundle: .module)
    static let notDate = String(localized: "Enter a date.", bundle: .module)
    static let notDateTime = String(localized: "Enter a date and time.", bundle: .module)
    static let notNumber = String(localized: "Enter a number.", bundle: .module)
    static let notInteger = String(localized: "Enter a whole number.", bundle: .module)
    static let notBoolean = String(localized: "Select or deselect the checkbox.", bundle: .module)
    static let notAChoice = String(localized: "Select one of the options.", bundle: .module)
    static let notAList = String(localized: "Select one or more options.", bundle: .module)
    static let itemNotAChoice = String(localized: "Select only the options shown.", bundle: .module)
    /// The message for an answer key that is not a property of the schema.
    /// Only the check at Send Answer finds this rule.
    static let notInForm = String(localized: "This form doesn’t have this field.", bundle: .module)

    /// The message for a text that is shorter than `minLength`.
    ///
    /// The count is in Unicode code points
    /// (`PendingElicitation.codePointLength(_:)`). The text for the user says
    /// "characters".
    ///
    /// - Parameter count: The `minLength` of the field, in code points.
    /// - Returns: The localized message.
    static func tooShort(_ count: Int) -> String {
      String(localized: "Enter at least \(count) characters.", bundle: .module)
    }

    /// The message for a text that is longer than `maxLength`.
    ///
    /// The count is in Unicode code points
    /// (`PendingElicitation.codePointLength(_:)`). The text for the user says
    /// "characters".
    ///
    /// - Parameter count: The `maxLength` of the field, in code points.
    /// - Returns: The localized message.
    static func tooLong(_ count: Int) -> String {
      String(localized: "Enter up to \(count) characters.", bundle: .module)
    }

    static func belowMinimum(_ bound: Double) -> String {
      String(localized: "Enter \(text(of: bound)) or more.", bundle: .module)
    }

    static func aboveMaximum(_ bound: Double) -> String {
      String(localized: "Enter \(text(of: bound)) or less.", bundle: .module)
    }

    static func tooFewItems(_ count: Int) -> String {
      String(localized: "Select \(count) or more items.", bundle: .module)
    }

    static func tooManyItems(_ count: Int) -> String {
      String(localized: "Select \(count) or fewer items.", bundle: .module)
    }

    /// The text of a bound, with no fraction for a whole number.
    private static func text(of bound: Double) -> String {
      Int(exactly: bound).map(String.init) ?? String(bound)
    }
  }
}

// MARK: - RFC 3339

/// The RFC 3339 `full-date` and `date-time` checks.
///
/// The checks read the digits and test them with a fixed Gregorian calendar
/// in UTC. They do not use a date formatter, so the result does not change
/// with the locale or the time zone.
private nonisolated enum RFC3339 {
  /// The number of hours in a day. An hour or an offset hour is less.
  private static let hoursPerDay = 24

  /// The number of minutes in an hour. A minute or an offset minute is less.
  private static let minutesPerHour = 60

  /// The largest second. RFC 3339 allows the second 60 for a leap second.
  private static let maximumSecond = 60

  /// The Gregorian calendar in UTC that validates the day.
  private static let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
  }()

  /// Tells whether `text` is an RFC 3339 `full-date`, for example
  /// `2026-09-16`.
  static func isFullDate(_ text: String) -> Bool {
    guard let match = text.wholeMatch(of: #/(\d{4})-(\d{2})-(\d{2})/#) else { return false }
    return isDate(year: match.1, month: match.2, day: match.3)
  }

  /// Tells whether `text` is an RFC 3339 `date-time`, for example
  /// `2026-09-16T10:00:00Z`.
  static func isDateTime(_ text: String) -> Bool {
    let pattern =
      #/(\d{4})-(\d{2})-(\d{2})[Tt](\d{2}):(\d{2}):(\d{2})(?:\.\d+)?(?:[Zz]|[+\-](\d{2}):(\d{2}))/#
    guard let match = text.wholeMatch(of: pattern),
      isDate(year: match.1, month: match.2, day: match.3),
      let hour = Int(match.4), let minute = Int(match.5), let second = Int(match.6)
    else { return false }
    guard hour < hoursPerDay, minute < minutesPerHour, second <= maximumSecond else {
      return false
    }
    if let offsetHour = match.7.flatMap({ Int($0) }),
      let offsetMinute = match.8.flatMap({ Int($0) })
    {
      return offsetHour < hoursPerDay && offsetMinute < minutesPerHour
    }
    return true
  }

  /// Tells whether the digits give a day of the Gregorian calendar.
  private static func isDate(year: Substring, month: Substring, day: Substring) -> Bool {
    guard let year = Int(year), let month = Int(month), let day = Int(day) else { return false }
    let components = DateComponents(year: year, month: month, day: day)
    return components.isValidDate(in: calendar)
  }
}
