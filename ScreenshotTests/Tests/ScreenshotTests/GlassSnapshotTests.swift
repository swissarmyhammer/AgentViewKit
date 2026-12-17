@testable import AgentViewKit
import EditorStyle
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

/// The snapshot images of the glass parts of the kit over the text of a
/// transcript, each in a real window on the screen, captured from the window
/// server (AVK-13, EditorKit `style.md` rule 9).
///
/// The window server draws the Liquid Glass of each part as the app shows it,
/// with the real views on the glass: the header of a thread, the composer with
/// the EditorKit editor and its accessory row, the request deck in the bar
/// with its cards, and the scroll-to-bottom pill with the composer in one
/// `FloatingGlassContainer`.
///
/// Clear glass over the plain window background shows almost no pixels. In
/// a thread, the transcript scrolls under the bottom bar. Thus each glass
/// part is at the bottom of its image, over text (``overText(_:)``), so that
/// the image shows the glass.
///
/// Each test records the image of the capture, `<name>-light.png` and
/// `<name>-dark.png`, for the review gallery.
@Suite(.serialized, .hostedSerially) @MainActor struct GlassSnapshotTests {
  /// The size of the image of the floating controls of the thread, in
  /// points.
  static let controlsSize = CGSize(width: 480, height: 200)

  /// The number of new items that the scroll-to-bottom pill shows.
  static let newItemCount = 3

  /// The spacing of the style between two floating controls.
  static var spacing: CGFloat { EditorStyle.default.spacing.s }

  /// Shows `view` over text in each look and records its image for the review
  /// gallery.
  ///
  /// - Parameters:
  ///   - view: The glass part to show.
  ///   - name: The name of the view in the image name, such as
  ///     `composer-field`.
  ///   - size: The size of the image, in points.
  /// - Throws: ``ReviewGallerySection/MissingSectionError`` when no section
  ///   knows `name`, or the error of the capture.
  static func generate(_ view: some View, named name: String, size: CGSize) async throws {
    try await ReviewGalleryScreenTests.gallery.record(
      suite: try ReviewGallerySection.suite(of: name),
        named: try ReviewGallerySection.imageName(of: name), size: size) { _ in
      overText(view)
    }
  }

  /// The Markdown text under the glass: two plain paragraphs of a transcript.
  static let backdropMarkdown: LocalizedStringKey = """
    The migration copies the invoices of each month to the new `invoices_v2` table. \
    The total of **each month** stays the same, so the old table can go.

    The next step adds an index on the date of each invoice, so that the report \
    of one month reads fewer rows.
    """

  /// The number of copies of ``backdropMarkdown`` under the glass. The
  /// copies fill each image, so that the text goes under the glass part.
  static let backdropCopies = 4

  /// The text that fills an image behind a part: ``backdropCopies`` copies
  /// of ``backdropMarkdown`` from the top of the image, as a transcript.
  ///
  /// The text is a SwiftUI `Text` of Markdown, which draws in its first
  /// layout pass with no load, so each capture shows the same text.
  static var backdrop: some View {
    let margin = EditorStyle.default.spacing.m
    return VStack(alignment: .leading, spacing: margin) {
      ForEach(0..<backdropCopies, id: \.self) { _ in
        Text(backdropMarkdown)
      }
    }
    .padding(margin)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    .clipped()
  }

  /// `part` at the bottom of the image, over text that fills the image
  /// (``backdrop``), as the bottom bar of a thread is over the transcript.
  ///
  /// - Parameter part: The glass part.
  /// - Returns: The part over the text.
  static func overText(_ part: some View) -> some View {
    ZStack(alignment: .bottom) {
      backdrop
      part.padding(EditorStyle.default.spacing.m)
    }
  }

  /// The composer of `session` in one `FloatingGlassContainer`, as in the
  /// composer slot of ``AgentThreadView``: the field of the composer with the
  /// EditorKit editor, above the accessory row. The row shows the Stop button
  /// while the agent of `session` runs.
  ///
  /// - Parameter session: The session of the composer.
  /// - Returns: The view.
  static func composer(for session: SessionModel) -> some View {
    FloatingGlassContainer(spacing: spacing) {
      SnapshotFixtures.composer(for: session)
    }
  }

  /// The floating controls of a thread: the scroll-to-bottom pill and the
  /// composer in one `FloatingGlassContainer`, as in the bottom bar of
  /// ``AgentThreadView`` (D110 (c)).
  static var floatingControls: some View {
    FloatingGlassContainer(spacing: spacing) {
      VStack(spacing: spacing) {
        ScrollToBottomPill(newItemCount: newItemCount) {}
        SnapshotFixtures.composer(for: SnapshotFixtures.idleSession)
      }
    }
  }

  /// The size of the image of the thread header, in points.
  static let headerSize = CGSize(width: 480, height: 140)

  /// The header of a thread: the status line in a repository (D194), on
  /// the floating glass of the kit in one `FloatingGlassContainer`, as in
  /// the top bar of ``AgentThreadView``.
  static var threadHeader: some View {
    StatusLineGalleryFixtures.repositoryHeader
  }

  @Test func theHeaderOfTheThread() async throws {
    try await Self.generate(Self.threadHeader, named: "thread-header", size: Self.headerSize)
  }

  @Test func theComposer() async throws {
    try await Self.generate(
      Self.composer(for: SnapshotFixtures.idleSession), named: "composer-field-idle",
      size: SnapshotFixtures.composerSize)
  }

  @Test func theComposerWhileTheAgentRuns() async throws {
    try await Self.generate(
      Self.composer(for: SnapshotFixtures.runningSession), named: "composer-field-running",
      size: SnapshotFixtures.composerSize)
  }

  /// The composer of a failed turn: the state line of the accessory row in
  /// the failure tone, with the round Show Error button, between the
  /// context gauge and the send button (the user, 2026-12-04).
  @Test func theComposerOfAFailedTurn() async throws {
    try await Self.generate(
      Self.composer(for: SnapshotFixtures.failedSession).environment(\.composerShowsTranscriptItem, ComposerShowItemAction { _ in }),
      named: "composer-field-failed", size: SnapshotFixtures.composerSize)
  }

  /// The composer while dictation records (^dj4hchg): the listening symbol
  /// of the dictation button filled to the live input level of
  /// ``RecordingComposer/level``, through EditorKit's variable value.
  @Test func theComposerWhileRecording() async throws {
    let composer = RecordingComposer()
    let recordingName = "composer-field-recording"

    try await ReviewGalleryScreenTests.gallery.record(
      suite: try ReviewGallerySection.suite(of: recordingName),
        named: try ReviewGallerySection.imageName(of: recordingName), size: SnapshotFixtures.composerSize,
      settle: { mount in try await composer.startRecording(in: mount) },
      content: { _ in composer.makeComposer() })
  }

  /// The request deck in the bar over text. Its name is not the name
  /// `request-deck-bar` of the image of `HostedSnapshotTests`, because each
  /// image of one section must have a name of its own.
  ///
  /// The deck has the margin of ``overText(_:)`` around it here, so it is
  /// taller than the image of `HostedSnapshotTests`: the window gets the
  /// height of the deck and its margin (`ReviewFittedSize`), and never clips
  /// it. The text under the glass fills any height, so the measure leaves it
  /// out.
  @Test func theRequestDeckInTheBar() async throws {
    let size = ReviewFittedSize.size(
      of: SnapshotFixtures.deckInBar.padding(EditorStyle.default.spacing.m),
      width: SnapshotFixtures.requestDeckSize.width, minimumHeight: SnapshotFixtures.requestDeckSize.height)
    try await Self.generate(SnapshotFixtures.deckInBar, named: "request-deck-bar-over-text", size: size)
  }

  /// The name of each image of the floating notes, and whether its views
  /// read Reduce Transparency.
  nonisolated static let floatingNotes = [("floating-notes", false), ("floating-notes-reduce-transparency", true)]

  /// The name of each image of the floating sign-in card, and whether its
  /// views read Reduce Transparency.
  nonisolated static let floatingSignInCards = [("floating-sign-in", false), ("floating-sign-in-reduce-transparency", true)]

  @Test func theFloatingControlsOfTheThread() async throws {
    try await Self.generate(Self.floatingControls, named: "floating-controls", size: Self.controlsSize)
  }

  /// The status notes of a thread that float over the transcript
  /// (TestudoApp D213): the notice of the top bar and the state banner "The
  /// agent is ready" of the bottom bar, each on the glass of the status line,
  /// over rows of the list scrolled away from the bottom
  /// (``FloatingNoteGalleryFixtures``). The second image shows the views
  /// with Reduce Transparency, where the glass of each note is opaque.
  ///
  /// - Parameters:
  ///   - name: The name of the image.
  ///   - reducesTransparency: Whether the views read Reduce Transparency.
  @Test(arguments: floatingNotes)
  func theFloatingNotesOverTheTranscript(named name: String, reducesTransparency: Bool) async throws {
    try await FloatingNoteGalleryFixtures.recordNotes(named: name, reducesTransparency: reducesTransparency)
  }

  /// The sign-in card of the bottom bar of a thread, which floats over the
  /// transcript (TestudoApp D213): the card is on the glass of the status
  /// line, over rows of the list scrolled away from the bottom, and its
  /// buttons take the bordered style on that glass
  /// (``FloatingNoteGalleryFixtures``). The second image shows the views
  /// with Reduce Transparency, where the glass of the card is opaque.
  ///
  /// - Parameters:
  ///   - name: The name of the image.
  ///   - reducesTransparency: Whether the views read Reduce Transparency.
  @Test(arguments: floatingSignInCards)
  func theFloatingSignInCardOverTheTranscript(named name: String, reducesTransparency: Bool) async throws {
    try await FloatingNoteGalleryFixtures.recordSignIn(named: name, reducesTransparency: reducesTransparency)
  }

  /// The size of the image of a side card, in points.
  static let sideCardSize = CGSize(width: 400, height: 240)

  /// The size of the image of a side card with the work of its fork, in
  /// points.
  static let sideCardWorkSize = CGSize(width: 400, height: 420)

  /// The question of the side card of the snapshots.
  static let sideQuestion = "What does the parser do?"

  /// The side card of `/btw` (D205) with the question and the answer of its
  /// fork, at the width of a card of the trailing stack of a thread.
  ///
  /// - Parameter fork: The session model of the fork.
  /// - Returns: The card.
  static func sideCard(of fork: SessionModel) -> some View {
    SideQuestionCard(question: sideQuestion, session: fork, onOpen: {}, onClose: {})
      .frame(width: SideCardLayout.defaultCardWidth)
  }

  /// The side card with the work of its fork in the rows of the thread: a
  /// collapsed thought, a completed `runCode` call with its collapsed
  /// output, and the answer, and the Send to Chat, Open and Close buttons.
  @Test func theSideCardWithItsAnswer() async throws {
    let fork = SessionModel.preview(
      transcript: [
        .user(Self.sideQuestion),
        .thought("I read the parser first."),
        .update(
          .toolCallUpdate(
            ToolCallUpdate(
              toolCallId: ToolCallId(rawValue: "side-card-run"),
              content: .value([.content(Content(content: .text(TextContent(text: "{\"tokens\":42}"))))]),
              name: .value("runCode"),
              rawInput: .value(.object(["code": .string("return parser.tokens.count;")])),
              status: .value(.completed),
              title: .value("runCode")))),
        .agent("It reads the **tokens** of each line."),
      ])

    try await Self.generate(Self.sideCard(of: fork), named: "side-card", size: Self.sideCardWorkSize)
  }

  /// The side card of a fork that waits for a permission (the preview
  /// sample, with one pending permission request): "Needs input" and the
  /// Open and Close buttons.
  @Test func theSideCardThatNeedsInput() async throws {
    try await Self.generate(
      Self.sideCard(of: .previewSample), named: "side-card-needs-input", size: Self.sideCardSize)
  }

  /// The completion list of the composer, open on a slash over the two
  /// commands of ``SnapshotFixtures/commandsSession``, on its own glass above
  /// the field. Each row is EditorKit's `EditorCompletionRow`, with the name
  /// of the command and, for `/compact`, the hint of its input as the
  /// detail. The first row is selected.
  @Test func theCompletionListOfTheComposer() async throws {
    let composer = CompletionListComposer()
    let completionListName = "composer-completion-list"

    try await ReviewGalleryScreenTests.gallery.record(
      suite: try ReviewGallerySection.suite(of: completionListName),
        named: try ReviewGallerySection.imageName(of: completionListName), size: SnapshotFixtures.completionListSize,
      settle: { mount in try await composer.openList(in: mount) },
      content: { _ in composer.makeComposer() })
  }
}
