import Darwin
import FolderWatch
import Foundation

/// The warning sign of the status line when the changes of the folder can
/// show late for a reason that stays (card ^s6w9zbk).
///
/// ``sign(for:)`` is the one place that decides whether the line shows the
/// sign, and its words. The line shows a small symbol after the modules of
/// the folder and of git, in the secondary color, with ``help`` as its
/// accessibility value. The help tells the state, and why:
/// the reason comes from the state.
///
/// - ``StatusLineWatchState/failed(_:)`` shows the sign: FSEvents could not
///   start the watch, so the folder is not watched, and the line reads the
///   folder only at the end of each turn. The errors
///   `FolderWatchError.stopped` and `FolderWatchError.cancelled` show no
///   sign: the app stopped the watcher on purpose (`FolderWatcher.stop()`),
///   or a cancel of the task of the watch ended its wait while the watcher
///   runs on. Neither is a fault that a person must act on.
/// - ``StatusLineWatchState/notWatched(markerError:)`` with an error shows the
///   sign: the system refused the marker of the folder, for example for a
///   folder of a different owner or on a read-only volume. The stream still
///   watches the folder and the line reads at each event, but no event can
///   prove the watch, so a change can show late. That stays for the whole
///   session.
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

  /// The reason of the state, such as "The folder is on a read-only
  /// volume."
  public let reason: String

  /// The accessibility value of the sign: the state,
  /// ``reason``, and for a folder that is not watched, when the line reads
  /// the folder.
  public let help: String

  /// Makes a sign with the symbol of the kit.
  ///
  /// - Parameters:
  ///   - label: The accessibility label.
  ///   - lead: The sentence that tells the state.
  ///   - reason: The reason of the state.
  ///   - end: The sentence after the reason, or `nil` for none.
  init(label: String, lead: String, reason: String, end: String? = nil) {
    symbolName = AgentSymbol.folderNotWatched
    self.label = label
    self.reason = reason
    help = [lead, reason, end].compactMap(\.self).joined(separator: " ")
  }

  /// The sign of a watch state, or `nil` for no sign. This function is the
  /// one place that decides whether the status line shows the sign.
  ///
  /// - Parameter state: The watch state of the model
  ///   (``StatusLineModel/watchState``).
  /// - Returns: The sign, or `nil` when the folder is watched, is not
  ///   followed, waits for the proof of a new watch, has a watcher that the
  ///   app stopped, or has a watch that was cancelled.
  public static func sign(for state: StatusLineWatchState) -> StatusLineWatchSign? {
    switch state {
    case .off, .live, .notWatched(markerError: nil):
      nil
    case .notWatched(markerError: let code?):
      StatusLineWatchSign(
        label: String(
          localized: "Folder watch not proved", bundle: .module,
          comment: "The VoiceOver label of the warning sign of the status line when a change can show late."),
        lead: String(
          localized: "The status line cannot prove that this folder is watched, so a change can show late.",
          bundle: .module,
          comment: "The first sentence of the VoiceOver value of the status line sign when a change can show late."),
        reason: reason(ofMarkerError: code))
    case .failed(let error):
      reason(of: error).map(failedSign(reason:))
    }
  }

  /// The sign of a watch that FSEvents could not start.
  ///
  /// - Parameter reason: Why the watch could not start (``reason(of:)``).
  /// - Returns: The sign.
  private static func failedSign(reason: String) -> StatusLineWatchSign {
    StatusLineWatchSign(
      label: String(
        localized: "Folder not watched", bundle: .module,
        comment: "The VoiceOver label of the warning sign of the status line when the folder is not watched."),
      lead: String(
        localized: "This folder is not watched for changes.", bundle: .module,
        comment: "The first sentence of the VoiceOver value of the status line sign when the folder is not watched."),
      reason: reason,
      end: String(
        localized: "The status line reads the folder again at the end of each turn.", bundle: .module,
        comment: "The last sentence of the VoiceOver value of the status line sign when the folder is not watched."))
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

  /// Why the system refused the marker of the folder. The marker reads the
  /// access of the folder (`stat`) and writes its mode again (`chmod`).
  ///
  /// - Parameter code: The error number of the system, such as `EPERM`.
  /// - Returns: The reason, as one sentence.
  static func reason(ofMarkerError code: Int32) -> String {
    switch code {
    case EPERM:
      // `chmod` gives EPERM for a folder of a different owner, and also for a
      // refusal of the sandbox, of System Integrity Protection, or of an
      // immutable flag.
      String(
        localized: """
          You are not the owner of the folder, or macOS does not let the status line write a mark to the folder.
          """,
        bundle: .module,
        comment: "The reason in the VoiceOver value of the warning sign of the status line.")
    case EACCES:
      // `stat` and `chmod` give EACCES when a folder above cannot be searched.
      String(
        localized: "You do not have permission to open a folder above this folder.", bundle: .module,
        comment: "The reason in the VoiceOver value of the warning sign of the status line.")
    case EROFS:
      String(
        localized: "The folder is on a read-only volume.", bundle: .module,
        comment: "The reason in the VoiceOver value of the warning sign of the status line.")
    case ENOENT:
      String(
        localized: "The folder is not there.", bundle: .module,
        comment: "The reason in the VoiceOver value of the warning sign of the status line.")
    default:
      String(
        localized: "The system gave this error: \(FolderMarkerFailure(code: code).description).",
        bundle: .module,
        comment: "The reason in the VoiceOver value of the warning sign of the status line: the message of the system.")
    }
  }

  /// Why FSEvents could not start the watch.
  ///
  /// - Parameter error: The error of the start.
  /// - Returns: For `FolderWatchError.streamNotStarted`, a reason that names
  ///   the path and gives the likely cause (apps on this Mac watch too many
  ///   folders) without the term FSEvents. `nil` when the error is no fault
  ///   that a person must act on, so the line shows no sign:
  ///   `FolderWatchError.stopped` and `FolderWatchError.cancelled`.
  static func reason(of error: FolderWatchError) -> String? {
    switch error {
    case .streamNotStarted(let path):
      String(
        localized: """
          macOS could not watch \(path) for changes and gave no reason. \
          The likely cause is that apps on this Mac watch too many folders.
          """,
        bundle: .module,
        comment: "The reason in the VoiceOver value of the warning sign of the status line: the path of the folder.")
    case .stopped:
      // The app stopped the watcher on purpose, for example at its end.
      nil
    case .cancelled:
      // This arm is here only because the switch must be exhaustive:
      // StatusLineModel never gives a cancelled watch as a failure.
      nil
    }
  }
}
