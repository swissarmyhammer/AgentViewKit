import Darwin
import FolderWatch
import Foundation

/// The warning sign of the status line when the folder is not watched for a
/// reason that stays (card ^s6w9zbk).
///
/// ``sign(for:)`` is the one place that decides whether the line shows the
/// sign, and its words. The line shows a small symbol after the modules of
/// the folder and of git, in the secondary color, with ``help`` as its
/// tooltip and its accessibility value. The help tells that the folder is
/// not watched, and why: the reason comes from the state.
///
/// - ``StatusLineWatchState/failed(_:)`` shows the sign: FSEvents could not
///   start the watch, and the line reads the folder only at the end of each
///   turn.
/// - ``StatusLineWatchState/notWatched(markerError:)`` with an error shows the
///   sign: the system refused the marker of the folder, for example for a
///   folder of a different owner or on a read-only volume. That stays for the
///   whole session.
/// - ``StatusLineWatchState/notWatched(markerError:)`` with no error shows no
///   sign: it is normal for some seconds after each start of a watch.
/// - ``StatusLineWatchState/off`` and ``StatusLineWatchState/live`` show no
///   sign.
nonisolated public struct StatusLineWatchSign: Hashable, Sendable {
  /// The accessibility identifier of the sign.
  public static let identifier = "agent-status-line-watch-sign"

  /// The modules after which the sign shows: the folder and its git state.
  static let folderModules: Set<StatusLineModuleID> = [.directory, .gitBranch, .gitStatus, .gitState]

  /// The name of the SF Symbol of the sign.
  public let symbolName: String

  /// The accessibility label of the sign, such as "Folder not watched".
  public let label: String

  /// Why the folder is not watched, such as "The folder has a different
  /// owner."
  public let reason: String

  /// The tooltip and the accessibility value of the sign: that the folder
  /// is not watched, ``reason``, and when the line reads the folder.
  public let help: String

  /// Makes a sign with the symbol of the kit and a reason.
  ///
  /// - Parameter reason: Why the folder is not watched.
  init(reason: String) {
    symbolName = AgentSymbol.folderNotWatched
    label = String(
      localized: "Folder not watched", bundle: .module,
      comment: "The VoiceOver label of the warning sign of the status line.")
    self.reason = reason
    let lead = String(
      localized: "This folder is not watched for changes.", bundle: .module,
      comment: "The first sentence of the tooltip of the warning sign of the status line.")
    let end = String(
      localized: "The status line reads the folder again at the end of each turn.", bundle: .module,
      comment: "The last sentence of the tooltip of the warning sign of the status line.")
    help = [lead, reason, end].joined(separator: " ")
  }

  /// The sign of a watch state, or `nil` for no sign. This function is the
  /// one place that decides whether the status line shows the sign.
  ///
  /// - Parameter state: The watch state of the model
  ///   (``StatusLineModel/watchState``).
  /// - Returns: The sign, or `nil` when the folder is watched, is not
  ///   followed, or waits for the proof of a new watch.
  public static func sign(for state: StatusLineWatchState) -> StatusLineWatchSign? {
    switch state {
    case .off, .live, .notWatched(markerError: nil):
      nil
    case .notWatched(markerError: let code?):
      StatusLineWatchSign(reason: reason(ofMarkerError: code))
    case .failed(let error):
      StatusLineWatchSign(reason: reason(of: error))
    }
  }

  /// The position of the sign in the parts of a line: after the last part
  /// of the folder and git modules, or at the end of the line when no such
  /// part shows.
  ///
  /// - Parameter pieces: The parts of the rendered line.
  /// - Returns: The index in `pieces` before which the sign shows.
  public static func position(in pieces: [StatusLinePiece]) -> Int {
    guard let last = pieces.lastIndex(where: { $0.module.map(folderModules.contains) == true }) else {
      return pieces.count
    }
    return last + 1
  }

  /// Why the system refused the marker of the folder.
  ///
  /// - Parameter code: The error number of the system, such as `EPERM`.
  /// - Returns: The reason, as one sentence.
  static func reason(ofMarkerError code: Int32) -> String {
    switch code {
    case EPERM:
      String(
        localized: "The folder has a different owner.", bundle: .module,
        comment: "The reason in the tooltip of the warning sign of the status line.")
    case EACCES:
      String(
        localized: "You do not have permission to change the folder.", bundle: .module,
        comment: "The reason in the tooltip of the warning sign of the status line.")
    case EROFS:
      String(
        localized: "The folder is on a read-only volume.", bundle: .module,
        comment: "The reason in the tooltip of the warning sign of the status line.")
    case ENOENT:
      String(
        localized: "The folder is not there.", bundle: .module,
        comment: "The reason in the tooltip of the warning sign of the status line.")
    default:
      String(
        localized: "The system refused the watch: \(FolderMarkerFailure(code: code).description).",
        bundle: .module,
        comment: "The reason in the tooltip of the warning sign of the status line: the message of the system.")
    }
  }

  /// Why FSEvents could not start the watch.
  ///
  /// - Parameter error: The error of the start.
  /// - Returns: The reason.
  static func reason(of error: FolderWatchError) -> String {
    switch error {
    case .streamNotStarted(let path):
      String(
        localized:
          "macOS could not start the watch of \(path) and gave no reason. The likely cause is too many folder watches.",
        bundle: .module,
        comment: "The reason in the tooltip of the warning sign of the status line: the path of the folder.")
    }
  }
}
