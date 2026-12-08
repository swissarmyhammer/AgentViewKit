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
    .failed(.streamNotStarted(path: failedPath)),
  ]

  /// The sentence before the reason, in each help text.
  static let lead = "This folder is not watched for changes."

  /// The sentence after the reason, in each help text.
  static let end = "The status line reads the folder again at the end of each turn."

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

  @Test func aFolderOfADifferentOwnerHasASignWithThatReason() throws {
    let sign = try #require(StatusLineWatchSign.sign(for: .notWatched(markerError: EPERM)))

    #expect(sign.reason == "The folder has a different owner.")
    #expect(sign.help == "\(Self.lead) The folder has a different owner. \(Self.end)")
  }

  @Test func aFolderOnAReadOnlyVolumeHasASignWithThatReason() throws {
    let sign = try #require(StatusLineWatchSign.sign(for: .notWatched(markerError: EROFS)))

    #expect(sign.reason == "The folder is on a read-only volume.")
  }

  @Test func aFolderWithNoPermissionHasASignWithThatReason() throws {
    let sign = try #require(StatusLineWatchSign.sign(for: .notWatched(markerError: EACCES)))

    #expect(sign.reason == "You do not have permission to change the folder.")
  }

  @Test func aFolderThatIsNotThereHasASignWithThatReason() throws {
    let sign = try #require(StatusLineWatchSign.sign(for: .notWatched(markerError: ENOENT)))

    #expect(sign.reason == "The folder is not there.")
  }

  /// An error with no sentence of its own gives the message of the system.
  @Test func aDifferentMarkerErrorGivesTheMessageOfTheSystem() throws {
    let sign = try #require(StatusLineWatchSign.sign(for: .notWatched(markerError: EIO)))

    #expect(sign.reason == "The system refused the watch: \(FolderMarkerFailure(code: EIO).description).")
  }

  @Test func aWatchThatCouldNotStartHasASignWithItsPath() throws {
    let sign = try #require(StatusLineWatchSign.sign(for: .failed(.streamNotStarted(path: Self.failedPath))))

    #expect(
      sign.reason
        == "macOS could not start the watch of \(Self.failedPath) and gave no reason. "
        + "The likely cause is too many folder watches.")
    #expect(sign.help.hasPrefix(Self.lead) && sign.help.hasSuffix(Self.end))
    #expect(sign.label == "Folder not watched")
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

  /// The selector of the help of an element: SwiftUI puts the tooltip
  /// there.
  static let helpSelector = "accessibilityHelp"

  /// The line of a root session with a watch state.
  ///
  /// - Parameter state: The watch state.
  /// - Returns: The line.
  static func line(_ state: StatusLineWatchState) -> some View {
    var input = StatusLineModuleFixtures.input(folder: StatusLineModuleFixtures.cwd)
    input.watchState = state
    return StatusLineContent(
      input: input, definition: StatusLines.defaultDefinition, path: [], rootTitle: nil, select: { _ in })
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
      (
        label: accessibilityLabel(of: $0),
        value: accessibilityString(Self.valueDescriptionSelector, of: $0),
        help: accessibilityString(Self.helpSelector, of: $0)
      )
    }

    #expect(read?.label == sign.label)
    #expect(read?.value == sign.help)
    #expect(read?.help == sign.help)
  }
}
