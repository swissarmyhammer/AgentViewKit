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
    }
  }

  /// The suite of the images of the section: the order number with two
  /// digits, then the title, such as "01 Thread".
  var suite: String {
    let number = String(rawValue)
    let padding = String(repeating: "0", count: max(0, Self.orderNumberDigits - number.count))
    return "\(padding)\(number) \(title)"
  }

  /// The number of digits of the order number in a suite, so that the suites
  /// sort as text in the order of the cases.
  private static let orderNumberDigits = 2

  /// The section of each image name that ``stems`` does not give, or gives
  /// incorrectly. A name in this table wins over the stems.
  private static let sectionsByName: [String: ReviewGallerySection] = [
    "thread-status-symbols": .messagesAndToolCalls,
    "thread-status-symbols-expanded": .messagesAndToolCalls,
    "code-block": .codeAndOutput,
    "response-code-block": .codeAndOutput,
    "terminal": .codeAndOutput,
    "command-output": .codeAndOutput,
    "permission-card": .cardsAndRequests,
    "elicitation-form": .cardsAndRequests,
    "sign-in-card-signing-in": .cardsAndRequests,
    "session-notice": .cardsAndRequests,
    "thread-header": .statusLineAndBars,
    "statuses": .statusLineAndBars,
    "bottom-bar-buttons": .statusLineAndBars,
    "chip-rows-narrow": .listsAndRows,
    "file-icons": .listsAndRows,
    "config-controls": .buttonsAndControls,
    "attachment-inspector": .inspectors,
  ]

  /// The section of each group of image names: a name is in the group of a
  /// stem when it is the stem, or when it starts with the stem and a hyphen.
  private static let stems: [(stem: String, section: ReviewGallerySection)] = [
    ("thread", .thread),
    ("floating", .thread),
    ("diff", .codeAndOutput),
    ("composer", .composer),
    ("request-deck-bar", .cardsAndRequests),
    ("side-card", .cardsAndRequests),
    ("status", .statusLineAndBars),
    ("row", .listsAndRows),
    ("session-jump-list", .listsAndRows),
    ("buttons", .buttonsAndControls),
    ("states", .states),
    ("inspector", .inspectors),
  ]

  /// The section of the image `name`.
  ///
  /// - Parameter name: The name of the image, with no look, such as
  ///   `thread-timing`.
  /// - Returns: The section of the name, or `nil` for a name that no section
  ///   knows.
  static func section(of name: String) -> ReviewGallerySection? {
    sectionsByName[name]
      ?? stems.first { name == $0.stem || name.hasPrefix($0.stem + "-") }?.section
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
