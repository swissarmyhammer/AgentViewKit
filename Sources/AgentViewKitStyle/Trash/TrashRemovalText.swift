import Foundation

/// The text of the removal of an item of a ``TrashList``: when the user moved
/// the item to the Trash, and who did it.
public enum TrashRemovalText {
  /// The formatter of the relative time, with named words such as
  /// "yesterday". One formatter serves each row.
  private static let relativeFormatter: RelativeDateTimeFormatter = {
    let formatter = RelativeDateTimeFormatter()
    formatter.dateTimeStyle = .named
    return formatter
  }()

  /// The line of a row: "Moved to Trash <time>", and "by <name>" when the
  /// store knows who removed the item.
  ///
  /// The time is relative to `now`, with named words such as "yesterday",
  /// as the session list of AgentViewKit shows the time of a session.
  ///
  /// - Parameters:
  ///   - removedAt: The time of the removal.
  ///   - removedBy: The name of who removed the item, or `nil`.
  ///   - now: The time that the relative time counts from.
  /// - Returns: The localized line.
  public static func line(removedAt: Date, removedBy: String?, relativeTo now: Date) -> String {
    let time = relativeFormatter.localizedString(for: removedAt, relativeTo: now)
    guard let removedBy else {
      return String(
        localized: "trash.removed", defaultValue: "Moved to Trash \(time)", bundle: .module,
        comment: "The removal line of a row of the Trash, with the relative time of the removal.")
    }
    return String(
      localized: "trash.removed-by", defaultValue: "Moved to Trash \(time) by \(removedBy)", bundle: .module,
      comment: "The removal line of a row of the Trash, with the relative time and who removed the item.")
  }

  /// The tooltip of the removal line: "Date Removed: <date and time>", as
  /// the column of Finder names it.
  ///
  /// - Parameter date: The time of the removal.
  /// - Returns: The localized tooltip.
  public static func dateRemoved(_ date: Date) -> String {
    let text = date.formatted(date: .abbreviated, time: .shortened)
    return String(
      localized: "trash.date-removed", defaultValue: "Date Removed: \(text)", bundle: .module,
      comment: "The tooltip of the removal line of a row of the Trash, with the date and the time of the removal.")
  }
}
