/// A section of the review gallery page: a group of images that show one
/// kind of view (^h17q1rs).
///
/// EditorKit's `ReviewGallery` makes one page section for each `suite` that
/// an image records, and sorts the sections by their suite text. The suite of
/// each section is its title with its order number in front, so the page
/// shows the sections in the order of the cases. The key screens stay in the
/// first section of the page, above these sections.
///
/// Each image of the gallery records the suite of its section
/// (``suite(of:)``). An image whose name has no section cannot go into the
/// gallery: the record throws.
nonisolated enum ReviewGallerySection: Int, CaseIterable, Sendable {
  /// The thread of a session, and the glass that floats over its transcript.
  case thread = 1

  /// The rows of the messages and the tool calls of a thread.
  case messagesAndToolCalls

  /// The code blocks, the terminal and command output, and the diffs.
  case codeAndOutput

  /// The composer and its completion list.
  case composer

  /// The cards and the requests: permission, elicitation, sign-in, notices
  /// and side cards.
  case cardsAndRequests

  /// The status line, the header, the bars and the statuses.
  case statusLineAndBars

  /// The lists, their rows, the chips and the file icons.
  case listsAndRows

  /// The buttons and the controls.
  case buttonsAndControls

  /// The normal, the selected and the focused state of each view.
  case states

  /// The inspectors.
  case inspectors

  /// Each place of the kit that shows a path, at a wide and a narrow width.
  case paths

  /// The error of an image whose name has no section.
  struct MissingSectionError: Error, CustomStringConvertible {
    /// The name of the image.
    let imageName: String

    /// The text of the error, with the name of the image.
    var description: String {
      "The image \"\(imageName)\" has no section of the review gallery. Add its name to ReviewGallerySection."
    }
  }

  /// The title of the section on the page, with no order number.
  var title: String {
    switch self {
    case .thread: "Thread"
    case .messagesAndToolCalls: "Messages and tool calls"
    case .codeAndOutput: "Code and output"
    case .composer: "Composer"
    case .cardsAndRequests: "Cards and requests"
    case .statusLineAndBars: "Status line and bars"
    case .listsAndRows: "Lists and rows"
    case .buttonsAndControls: "Buttons and controls"
    case .states: "States"
    case .inspectors: "Inspectors"
    case .paths: "Paths"
    }
  }

  /// The suite of the images of the section: the order number with two
  /// digits, then the title, such as "01 Thread".
  var suite: String {
    "\(Self.ordered(rawValue)) \(title)"
  }

  /// The number of digits of an order number, so that the numbers sort as
  /// text.
  private static let orderNumberDigits = 2

  /// An order number as text.
  ///
  /// - Parameter number: The number.
  /// - Returns: The number with zeros in front, such as "02".
  private static func ordered(_ number: Int) -> String {
    let text = String(number)
    return String(repeating: "0", count: max(0, orderNumberDigits - text.count)) + text
  }

  /// The name of each image of the section, with no look, in the order of
  /// the page: the plain view first, then its variants.
  ///
  /// This is the one list of the images of the gallery. An image that is not
  /// in the list cannot go into the gallery, and the page test fails when an
  /// image of the list is not on the page (``ReviewGalleryScreenTests``).
  var imageNames: [String] {
    switch self {
    case .thread:
      [
        "thread", "thread-timing", "thread-shared", "thread-shared-unavailable", "thread-external",
        "thread-external-narrow", "thread-external-composer", "floating-controls", "floating-notes",
        "floating-notes-reduce-transparency", "floating-sign-in", "floating-sign-in-reduce-transparency",
      ]
    case .messagesAndToolCalls: ["thread-status-symbols", "thread-status-symbols-expanded"]
    case .codeAndOutput:
      ["code-block", "response-code-block", "terminal", "command-output", "diff", "diff-unreadable"]
    case .composer:
      [
        "composer-idle", "composer-running", "composer-field-idle", "composer-field-running",
        "composer-field-recording", "composer-field-failed", "composer-completion-list",
      ]
    case .cardsAndRequests:
      [
        "permission-card", "elicitation-form", "request-deck-bar", "request-deck-bar-over-text",
        "sign-in-card-signing-in", "session-notice", "side-card", "side-card-needs-input",
      ]
    case .statusLineAndBars:
      [
        "thread-header", "status-line", "status-bar-context", "status-bar-title-lines", "status-banner", "statuses",
        "bottom-bar-buttons",
      ]
    case .listsAndRows:
      [
        "row-list-mixed", "row-sections", "row-sections-narrow", "row-source-icons", "session-jump-list",
        "session-jump-list-narrow", "chip-rows-narrow", "file-icons",
      ]
    case .buttonsAndControls: ["buttons-wide", "buttons-narrow", "config-controls"]
    case .states: Self.stateSubjects.flatMap { ["states-\($0)", "states-\($0)-not-key"] }
    case .inspectors:
      [
        "attachment-inspector", "inspector-attachment-builtin-one", "inspector-attachment-builtin-two",
        "inspector-attachment-builtin-narrow-one",
      ] + Self.inspectorPanelNames
    case .paths: ["paths-wide", "paths-narrow"]
    }
  }

  /// The views of the state gallery (``StateGalleryFixtures``).
  private static let stateSubjects = [
    "message", "tool-call", "permission", "elicitation-tab", "attachment", "attachment-chip", "path-chip",
    "diff-chip", "row", "bar-control",
  ]

  /// The subjects of the inspector images with one object and with two
  /// objects (``InspectorGalleryFixtures``): the rows of a thread first.
  private static let inspectorSubjectsWithTwoObjects = [
    "user-message", "agent-message", "thought", "tool-call", "terminal", "plan", "compaction", "session-message",
    "error", "unknown", "attachment-host", "session", "connection", "mcp-server",
  ]

  /// The subjects of the inspector images with one object only.
  private static let inspectorSubjectsWithOneObject = ["config-options", "tool-toggles"]

  /// The names of the panel images of the inspectors (``InspectorGallery``):
  /// the images of one subject stand together.
  private static var inspectorPanelNames: [String] {
    func names(of subject: String, counts: [String]) -> [String] {
      ["wide", "narrow"].flatMap { width in counts.map { "inspector-\(subject)-\(width)-\($0)" } }
    }
    return inspectorSubjectsWithTwoObjects.flatMap { names(of: $0, counts: ["one", "two"]) }
      + inspectorSubjectsWithOneObject.flatMap { names(of: $0, counts: ["one"]) }
  }

  /// The section of the image `name`.
  ///
  /// - Parameter name: The name of the image, with no look, such as
  ///   `thread-timing`.
  /// - Returns: The section of the name, or `nil` for a name that no section
  ///   knows.
  static func section(of name: String) -> ReviewGallerySection? {
    allCases.first { $0.imageNames.contains(name) }
  }

  /// The name that the image `name` records: its place in its section, then
  /// `name`, such as "02 thread-timing". EditorKit sorts the images of a
  /// section by name, so the page shows them in the order of
  /// ``imageNames``.
  ///
  /// - Parameter name: The name of the image, with no look.
  /// - Returns: The name with its order number in front.
  /// - Throws: ``MissingSectionError`` with the name, when no section knows
  ///   the name.
  static func imageName(of name: String) throws -> String {
    guard let index = section(of: name)?.imageNames.firstIndex(of: name) else {
      throw MissingSectionError(imageName: name)
    }
    return "\(ordered(index + 1)) \(name)"
  }

  /// The suite that the image `name` records, for EditorKit's
  /// `ReviewGallery.record(suite:named:...)`.
  ///
  /// - Parameter name: The name of the image, with no look.
  /// - Returns: The ``suite`` of the section of the name.
  /// - Throws: ``MissingSectionError`` with the name, when no section knows
  ///   the name.
  static func suite(of name: String) throws -> String {
    guard let section = section(of: name) else {
      throw MissingSectionError(imageName: name)
    }
    return section.suite
  }
}
