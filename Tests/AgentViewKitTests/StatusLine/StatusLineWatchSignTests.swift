import AgentViewKitTestSupport
import AppKit
import Darwin
import EditorTestSupport
import FolderWatch
import SwiftUI
import Testing

@testable import AgentViewKit

/// The warning sign of the status line when the folder is not watched for a
/// reason that stays (card ^s6w9zbk). ``StatusLineWatchSign/sign(for:)``
/// decides the sign, and the view shows the sign only when the function
/// gives one. Each view test reads the accessibility tree of a view in a
/// window that is never ordered in (``ControlProbe``), so no test shows a
/// window or takes the focus.
@MainActor @Suite struct StatusLineWatchSignTests {
  /// The path of the error of a watch that FSEvents could not start.
  nonisolated static let failedPath = "/Volumes/Work/Project/"

  /// A state of each kind: the states with no sign, and the states with a
  /// sign.
  nonisolated static let states: [StatusLineWatchState] = [
    .off, .live, .notWatched(markerError: nil), .notWatched(markerError: EPERM), .notWatched(markerError: EROFS),
    .failed(.streamNotStarted(path: failedPath)), .failed(.stopped), .failed(.cancelled),
  ]

  /// The value that a lookup in the catalog gives when the catalog has no
  /// entry for the key. It is not English text, so a missing entry fails a
  /// test that compares with the catalog.
  static let missingValue = "<no catalog entry>"

  /// The text of a key in the string catalog of the kit, with its
  /// arguments. A key with no entry gives ``missingValue``.
  ///
  /// - Parameters:
  ///   - key: The key, as the source writes it.
  ///   - arguments: The values of the `%@` of the key.
  /// - Returns: The text of the catalog.
  static func catalogText(_ key: String, _ arguments: String...) -> String {
    let format = Bundle.module.localizedString(forKey: key, value: missingValue, table: "Localizable")
    return String(format: format, arguments: arguments.map { $0 as NSString })
  }

  /// The first sentence of the help of a refused marker.
  static var markerLead: String {
    catalogText("The status line cannot prove that this folder is watched, so a change can show late.")
  }

  /// The first sentence of the help of a watch that could not start.
  static var failedLead: String { catalogText("This folder is not watched for changes.") }

  /// The last sentence of the help of a watch that could not start.
  static var failedEnd: String { catalogText("The status line reads the folder again at the end of each turn.") }

  // MARK: - The function

  @Test func aFolderThatIsNotFollowedHasNoSign() {
    #expect(StatusLineWatchSign.sign(for: .off) == nil)
  }

  @Test func aWatchedFolderHasNoSign() {
    #expect(StatusLineWatchSign.sign(for: .live) == nil)
  }

  /// A watch waits for its proof for some seconds after each start: that is
  /// normal, so it shows no sign.
  @Test func aWatchThatWaitsForItsProofHasNoSign() {
    #expect(StatusLineWatchSign.sign(for: .notWatched(markerError: nil)) == nil)
  }

  /// The app stopped the watcher on purpose (`FolderWatcher.stop()`), for
  /// example at its end: that is no fault that a person must act on, so it
  /// shows no sign. A production change that fails this test: the sign
  /// shows for each error of a watch that could not start.
  @Test func aWatcherThatTheAppStoppedHasNoSign() {
    #expect(StatusLineWatchSign.sign(for: .failed(.stopped)) == nil)
  }

  /// A cancel of the task of the watch ended its wait: the app no longer
  /// wants that watch, and the watcher itself runs on. That is no fault
  /// that a person must act on, so it shows no sign. A production change
  /// that fails this test: the sign shows for a cancelled watch.
  @Test func aWatchThatWasCancelledHasNoSign() {
    #expect(StatusLineWatchSign.sign(for: .failed(.cancelled)) == nil)
  }

  /// A refused marker does not stop the watch: the help tells that a change
  /// can show late, and does not tell that the folder is not watched.
  @Test func aRefusedMarkerTellsThatAChangeCanShowLateAndWhy() throws {
    let sign = try #require(StatusLineWatchSign.sign(for: .notWatched(markerError: EPERM)))
    let reason = Self.catalogText(
      "You are not the owner of the folder, or macOS does not let the status line write a mark to the folder.")

    #expect(sign.reason == reason)
    #expect(sign.help == "\(Self.markerLead) \(reason)")
    #expect(sign.label == Self.catalogText("Folder watch not proved"))
    #expect(!sign.help.contains(Self.failedLead) && !sign.help.contains(Self.failedEnd))
  }

  @Test func aFolderOnAReadOnlyVolumeHasASignWithThatReason() throws {
    let sign = try #require(StatusLineWatchSign.sign(for: .notWatched(markerError: EROFS)))

    #expect(sign.reason == Self.catalogText("The folder is on a read-only volume."))
  }

  @Test func aFolderAboveThatCannotBeSearchedHasASignWithThatReason() throws {
    let sign = try #require(StatusLineWatchSign.sign(for: .notWatched(markerError: EACCES)))

    #expect(sign.reason == Self.catalogText("You do not have permission to open a folder above this folder."))
  }

  @Test func aFolderThatIsNotThereHasASignWithThatReason() throws {
    let sign = try #require(StatusLineWatchSign.sign(for: .notWatched(markerError: ENOENT)))

    #expect(sign.reason == Self.catalogText("The folder is not there."))
  }

  /// An error with no sentence of its own gives the message of the system.
  @Test func aDifferentMarkerErrorGivesTheMessageOfTheSystem() throws {
    let sign = try #require(StatusLineWatchSign.sign(for: .notWatched(markerError: EIO)))

    #expect(
      sign.reason == Self.catalogText("The system gave this error: %@.", FolderMarkerFailure(code: EIO).description))
  }

  @Test func aWatchThatCouldNotStartTellsThatTheFolderIsNotWatchedAndWhy() throws {
    let sign = try #require(StatusLineWatchSign.sign(for: .failed(.streamNotStarted(path: Self.failedPath))))
    let reason = Self.catalogText(
      "macOS could not watch %@ for changes and gave no reason. "
        + "The likely cause is that apps on this Mac watch too many folders.", Self.failedPath)

    #expect(sign.reason == reason)
    #expect(sign.help == "\(Self.failedLead) \(reason) \(Self.failedEnd)")
    #expect(sign.label == Self.catalogText("Folder not watched"))
  }

  /// Each text of the sign has an entry in the catalog: a lookup gives the
  /// English text, not ``missingValue``.
  @Test func eachTextOfTheSignIsInTheCatalog() {
    let keys = [
      "Folder not watched", "Folder watch not proved", "This folder is not watched for changes.",
      "The status line cannot prove that this folder is watched, so a change can show late.",
      "The status line reads the folder again at the end of each turn.",
      "You are not the owner of the folder, or macOS does not let the status line write a mark to the folder.",
      "You do not have permission to open a folder above this folder.", "The folder is on a read-only volume.",
      "The folder is not there.", "The system gave this error: %@.",
      "macOS could not watch %@ for changes and gave no reason. "
        + "The likely cause is that apps on this Mac watch too many folders.",
    ]

    for key in keys {
      #expect(Bundle.module.localizedString(forKey: key, value: Self.missingValue, table: "Localizable") == key)
    }
  }

  @Test func theSymbolOfTheSignIsAnSFSymbol() throws {
    let sign = try #require(StatusLineWatchSign.sign(for: .notWatched(markerError: EPERM)))

    #expect(sign.symbolName == AgentSymbol.folderNotWatched)
    #expect(NSImage(systemSymbolName: sign.symbolName, accessibilityDescription: nil) != nil)
  }

  @Test func theSignShowsAfterTheLastFolderOrGitPart() {
    let pieces = [
      StatusLinePiece(module: .directory, spans: []), StatusLinePiece(module: nil, spans: []),
      StatusLinePiece(module: .gitBranch, spans: []), StatusLinePiece(module: .gitStatus, spans: []),
      StatusLinePiece(module: nil, spans: []), StatusLinePiece(module: .session, spans: []),
    ]

    #expect(StatusLineWatchSign.position(in: pieces) == 4)
    #expect(StatusLineWatchSign.position(in: Array(pieces.prefix(1))) == 1)
  }

  @Test func withNoFolderOrGitPartTheSignShowsAtTheEnd() {
    let pieces = [StatusLinePiece(module: .session, spans: []), StatusLinePiece(module: .time, spans: [])]

    #expect(StatusLineWatchSign.position(in: pieces) == 2)
    #expect(StatusLineWatchSign.position(in: []) == 0)
  }

  // MARK: - The view

  /// The selector of the value description of an element: SwiftUI puts the
  /// accessibility value of an image element there, and VoiceOver reads it.
  static let valueDescriptionSelector = "accessibilityValueDescription"

  /// The line of a root session with a watch state.
  ///
  /// - Parameter state: The watch state.
  /// - Returns: The line.
  static func line(
    _ state: StatusLineWatchState, definition: StatusLineDefinition = StatusLines.defaultDefinition
  ) -> some View {
    var input = StatusLineModuleFixtures.input(folder: StatusLineModuleFixtures.cwd)
    input.watchState = state
    return StatusLineContent(input: input, definition: definition, path: [], rootTitle: nil, select: { _ in })
  }

  /// A production change that fails this test: the view puts the sign at a
  /// different place than ``StatusLineWatchSign/position(in:)``, such as at
  /// the end of the line.
  @Test func theSignComesDirectlyAfterTheDirectoryModule() async throws {
    var definition = StatusLines.defaultDefinition
    definition.format = try StatusLineFormat(parsing: "$directory $session")
    let line = Self.line(.notWatched(markerError: EROFS), definition: definition)

    let identifiers = await ControlProbe.read(StatusLineView.identifier, in: line) { line in
      accessibilitySubtree(of: line).dropFirst().compactMap(accessibilityIdentifier(of:))
    }

    let order = try #require(identifiers).filter { $0.hasPrefix(StatusLineView.moduleIdentifierPrefix) }
    #expect(
      order == [
        StatusLineView.identifier(for: .directory), StatusLineWatchSign.identifier,
        StatusLineView.identifier(for: .session),
      ], "identifiers \(order)")
  }

  /// A production change that fails this test: the view shows the sign for
  /// a state with no sign, or shows no sign for a state with one.
  @Test(arguments: states)
  func theLineShowsTheSignOnlyWhenTheFunctionGivesOne(state: StatusLineWatchState) async {
    let identifiers = await ControlProbe.read(StatusLineView.identifier, in: Self.line(state)) { line in
      accessibilitySubtree(of: line).dropFirst().compactMap(accessibilityIdentifier(of:))
    }

    // The line is there in each state, so a missing sign is not a missing
    // line.
    let shown = identifiers.map { $0.contains(StatusLineWatchSign.identifier) }
    #expect(shown == (StatusLineWatchSign.sign(for: state) != nil), "identifiers \(String(describing: identifiers))")
  }

  /// A production change that fails this test: the sign gives no help, or
  /// a help that is not the help of the function, so VoiceOver does not
  /// read why the folder is not watched.
  @Test func theSignGivesTheHelpOfTheFunctionAsItsValue() async throws {
    let state = StatusLineWatchState.notWatched(markerError: EPERM)
    let sign = try #require(StatusLineWatchSign.sign(for: state))

    let read = await ControlProbe.read(StatusLineWatchSign.identifier, in: Self.line(state)) {
      (label: accessibilityLabel(of: $0), value: accessibilityString(Self.valueDescriptionSelector, of: $0))
    }

    #expect(read?.label == sign.label)
    #expect(read?.value == sign.help)
  }

  /// A production change that fails this test: the sign has its help as
  /// its tooltip (the user, 2026-12-10: "no help text in the UI"). The help
  /// stays the accessibility value of the sign.
  @Test func theSignHasNoTooltip() async throws {
    let state = StatusLineWatchState.notWatched(markerError: EPERM)

    let hint = try #require(await ControlProbe.hint(of: StatusLineWatchSign.identifier, in: Self.line(state)))

    #expect(hint == nil)
  }
}
