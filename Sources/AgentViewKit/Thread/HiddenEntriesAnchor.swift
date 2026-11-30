import SwiftUI

/// The row that a ``ConversationView`` keeps in view after a change of the
/// hidden entry kinds (``SwiftUI/View/hiddenTranscriptEntries(_:)``, card
/// ^7zhdtbq).
///
/// The change can remove the rows of most of the content. With a height
/// cache, the stack knows the exact heights of the rows that stay, so the
/// content becomes shorter in the first layout of the new set. The scroll
/// view then clamps the old offset to the new end, and the list reports the
/// rows at the bottom before the change action of the list runs. That
/// report pins the manager and replaces its rows in view, so the change
/// action can no longer find the row that was in view.
///
/// Thus the list gives the record each report of the rows in view before
/// it tells the manager (``noteReport(hidden:anchors:isShown:)``). The
/// first report of a new set keeps the row and the pin state of the
/// manager from before the report. The change action then takes the kept
/// row (``takeKeptRow(hidden:anchors:isShown:)``).
///
/// The record is not observable, so a report evaluates no body.
@MainActor
final class HiddenEntriesAnchor {
  /// The hidden kinds of the last report or change, or `nil` before the
  /// first report.
  private var hidden: Set<TranscriptEntryKind>?

  /// The report of a new set that came before its change action.
  private var kept = KeptReport.none

  /// The state of the first report of a new hidden set.
  private enum KeptReport {
    /// No report of a new set came since the last change action.
    case none

    /// A report of a new set came. The row is the row to keep in view, or
    /// `nil` when the list followed the bottom or no row in view stays.
    case reported(row: String?)
  }

  /// Records the state of the manager at the first report of a new hidden
  /// set, before the manager takes the report.
  ///
  /// - Parameters:
  ///   - kinds: The hidden kinds of the list at the report.
  ///   - anchors: The manager of the list, before the report.
  ///   - isShown: Tells if the list shows the row of a row key with the
  ///     hidden kinds `kinds`.
  func noteReport(
    hidden kinds: Set<TranscriptEntryKind>, anchors: ScrollAnchorManager, isShown: (String) -> Bool
  ) {
    guard let hidden else {
      hidden = kinds
      return
    }
    guard kinds != hidden, case .none = kept else { return }
    kept = .reported(row: Self.row(in: anchors, isShown: isShown))
  }

  /// The row to keep in view after a change to a new hidden set: the row
  /// that the first report of the set kept, or else the first row in view
  /// of the manager that the list still shows. The record then holds the
  /// new set.
  ///
  /// - Parameters:
  ///   - kinds: The new hidden kinds of the list.
  ///   - anchors: The manager of the list.
  ///   - isShown: Tells if the list shows the row of a row key.
  /// - Returns: The row key, or `nil` when the list follows the bottom or
  ///   no row in view stays.
  func takeKeptRow(
    hidden kinds: Set<TranscriptEntryKind>, anchors: ScrollAnchorManager, isShown: (String) -> Bool
  ) -> String? {
    let row: String?
    switch kept {
    case .none: row = Self.row(in: anchors, isShown: isShown)
    case .reported(let reportedRow): row = reportedRow
    }
    hidden = kinds
    kept = .none
    return row
  }

  /// The first row in view of a manager that the list shows, or `nil` when
  /// the manager follows the bottom.
  ///
  /// - Parameters:
  ///   - anchors: The manager.
  ///   - isShown: Tells if the list shows the row of a row key.
  /// - Returns: The row key, or `nil`.
  private static func row(in anchors: ScrollAnchorManager, isShown: (String) -> Bool) -> String? {
    guard !anchors.isPinnedToBottom else { return nil }
    return anchors.visibleIDs.first(where: isShown)
  }
}
