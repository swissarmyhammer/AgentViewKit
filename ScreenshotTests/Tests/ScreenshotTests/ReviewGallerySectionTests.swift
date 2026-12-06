import Testing

/// The sections of the review gallery page (^h17q1rs): the order of the
/// sections, and the section of each image that the gallery records.
///
/// These tests show no window and capture nothing, so they hold no lock.
@Suite nonisolated struct ReviewGallerySectionTests {
  /// The subjects of the inspector images with one object and with two
  /// objects (``InspectorGalleryFixtures/subjects``).
  static let inspectorSubjectsWithTwoObjects = [
    "attachment-host", "session", "connection", "mcp-server", "user-message", "agent-message", "thought",
    "tool-call", "terminal", "plan", "compaction", "session-message", "unknown", "error",
  ]

  /// The subjects of the inspector images with one object only.
  static let inspectorSubjectsWithOneObject = ["config-options", "tool-toggles"]

  /// The widths of the inspector images (``InspectorGallery``).
  static let inspectorWidths = ["narrow", "wide"]

  /// The names of the panel images of the inspectors, which
  /// ``InspectorGallery`` makes from the subject, the width and the count.
  static var inspectorPanelNames: [String] {
    let one = (inspectorSubjectsWithTwoObjects + inspectorSubjectsWithOneObject).flatMap { subject in
      inspectorWidths.map { "inspector-\(subject)-\($0)-one" }
    }
    let two = inspectorSubjectsWithTwoObjects.flatMap { subject in
      inspectorWidths.map { "inspector-\(subject)-\($0)-two" }
    }
    return one + two
  }

  /// The views of the state gallery (``StateGalleryFixtures/subjects``).
  static let stateSubjects = [
    "states-message", "states-tool-call", "states-permission", "states-attachment-chip", "states-attachment",
    "states-path-chip", "states-elicitation-tab", "states-diff-chip", "states-row", "states-bar-control",
  ]

  /// The names of the state images, with a key window and with a window
  /// that is not key.
  static var stateNames: [String] {
    stateSubjects + stateSubjects.map { $0 + "-not-key" }
  }

  /// Each image name that the gallery records, with its section.
  static var recordedImages: [(name: String, section: ReviewGallerySection)] {
    let named: [(String, ReviewGallerySection)] = [
      ("thread", .thread),
      ("thread-timing", .thread),
      ("thread-shared", .thread),
      ("thread-shared-unavailable", .thread),
      ("thread-external", .thread),
      ("thread-external-narrow", .thread),
      ("thread-external-composer", .thread),
      ("floating-controls", .thread),
      ("floating-notes", .thread),
      ("floating-notes-reduce-transparency", .thread),
      ("floating-sign-in", .thread),
      ("floating-sign-in-reduce-transparency", .thread),
      ("thread-status-symbols", .messagesAndToolCalls),
      ("thread-status-symbols-expanded", .messagesAndToolCalls),
      ("code-block", .codeAndOutput),
      ("response-code-block", .codeAndOutput),
      ("terminal", .codeAndOutput),
      ("command-output", .codeAndOutput),
      ("diff", .codeAndOutput),
      ("diff-unreadable", .codeAndOutput),
      ("composer-idle", .composer),
      ("composer-running", .composer),
      ("composer-field-idle", .composer),
      ("composer-field-running", .composer),
      ("composer-field-failed", .composer),
      ("composer-field-recording", .composer),
      ("composer-completion-list", .composer),
      ("permission-card", .cardsAndRequests),
      ("request-deck-bar", .cardsAndRequests),
      ("request-deck-bar-over-text", .cardsAndRequests),
      ("elicitation-form", .cardsAndRequests),
      ("sign-in-card-signing-in", .cardsAndRequests),
      ("session-notice", .cardsAndRequests),
      ("side-card", .cardsAndRequests),
      ("side-card-needs-input", .cardsAndRequests),
      ("thread-header", .statusLineAndBars),
      ("status-line", .statusLineAndBars),
      ("status-bar-context", .statusLineAndBars),
      ("status-bar-title-lines", .statusLineAndBars),
      ("status-banner", .statusLineAndBars),
      ("statuses", .statusLineAndBars),
      ("bottom-bar-buttons", .statusLineAndBars),
      ("row-sections", .listsAndRows),
      ("row-sections-narrow", .listsAndRows),
      ("row-list-mixed", .listsAndRows),
      ("row-source-icons", .listsAndRows),
      ("session-jump-list", .listsAndRows),
      ("session-jump-list-narrow", .listsAndRows),
      ("chip-rows-narrow", .listsAndRows),
      ("file-icons", .listsAndRows),
      ("buttons-narrow", .buttonsAndControls),
      ("buttons-wide", .buttonsAndControls),
      ("config-controls", .buttonsAndControls),
      ("attachment-inspector", .inspectors),
      ("inspector-attachment-builtin-one", .inspectors),
      ("inspector-attachment-builtin-narrow-one", .inspectors),
      ("inspector-attachment-builtin-two", .inspectors),
    ]
    return named + stateNames.map { ($0, .states) } + inspectorPanelNames.map { ($0, .inspectors) }
  }

  @Test func theSuitesSortedAsTextAreInTheOrderOfTheSections() {
    let suites = ReviewGallerySection.allCases.map(\.suite)

    #expect(suites.sorted() == suites)
  }

  @Test(arguments: recordedImages)
  func eachRecordedImageHasItsSection(named name: String, section: ReviewGallerySection) {
    #expect(ReviewGallerySection.section(of: name) == section)
  }

  @Test func theCodeTheTerminalTheCommandOutputAndTheDiffAreInOneSection() {
    let sections = Set(["code-block", "terminal", "command-output", "diff"].map(ReviewGallerySection.section(of:)))

    #expect(sections.count == 1)
  }

  @Test func aNameThatNoSectionKnowsHasNoSection() {
    #expect(ReviewGallerySection.section(of: "no-such-image") == nil)
  }

  @Test func theSuiteOfANameIsTheSuiteOfItsSection() throws {
    #expect(try ReviewGallerySection.suite(of: "terminal") == ReviewGallerySection.codeAndOutput.suite)
  }

  @Test func theSuiteOfANameWithNoSectionThrowsAnErrorThatNamesTheImage() {
    #expect {
      try ReviewGallerySection.suite(of: "no-such-image")
    } throws: { error in
      String(describing: error).contains("no-such-image")
    }
  }
}
