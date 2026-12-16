import EditorDiff
import EditorSwiftUI
import Foundation
import SwiftUI

/// Where a file of a diff is on disk, found through the locations of the tool
/// call that holds the diff (card ^w8wdh4e).
///
/// The path of a file of a git patch is relative to the root of the
/// repository, so it names no file. The call that made the patch also gives
/// the locations of its files, and a location is absolute. A file of the
/// patch that has a location takes the absolute path of the location, and its
/// line, so its chip is the chip of a location: the whole path is its
/// tooltip and its accessibility value, and it is the scope of its file.
nonisolated struct DiffFileLocation: Equatable, Sendable {
  /// The absolute path of the file after the change.
  let path: String

  /// The line of the location, or `nil` when the source gave none.
  let line: Int?

  /// The absolute path of the folder that the relative paths of the diff
  /// start from, with no separator at the end. It is empty when the paths of
  /// the diff are absolute.
  let root: String

  /// The origin of the file when the change renamed or copied it, with the
  /// old path as an absolute path when the root is known.
  ///
  /// - Parameter file: The file of the location.
  /// - Returns: The origin, or `nil` when the change is no rename and no
  ///   copy.
  func origin(of file: DiffSummary.FileSummary) -> AgentPathChip.Origin? {
    switch file.origin {
    case .renamed(let old)?: .renamed(from: absolute(old))
    case .copied(let old)?: .copied(from: absolute(old))
    case nil: nil
    }
  }

  /// The absolute form of the path of a file of the diff.
  ///
  /// - Parameter old: A path of the diff.
  /// - Returns: `old` when it is absolute, else `old` under the root.
  private func absolute(_ old: String) -> String {
    old.hasPrefix(DiffSummary.FileSummary.pathSeparator) ? old : root + DiffSummary.FileSummary.pathSeparator + old
  }
}

nonisolated extension DiffSummary.FileSummary {
  /// The location of this file among the locations of its tool call.
  ///
  /// - Parameter locations: The locations of the call, as ``hasPath(_:)``
  ///   reads them.
  /// - Returns: The first location that is the path of this file, or
  ///   `nil` when the call has none for it.
  func location(in locations: [ToolCallLocationChips.Location]) -> DiffFileLocation? {
    guard let found = locations.first(where: { hasPath($0.path) }) else { return nil }
    let root = String(found.path.dropLast(path.count + Self.pathSeparator.count))
    return DiffFileLocation(path: found.path, line: found.line, root: path.hasPrefix(Self.pathSeparator) ? "" : root)
  }
}

nonisolated extension DiffSummary.FileSummary {
  /// The origin of the file as the diff names it, when the change renamed or
  /// copied it, or `nil`. The old path is as relative as the path of the
  /// diff.
  var origin: AgentPathChip.Origin? {
    switch operation {
    case .rename(let old): .renamed(from: old)
    case .copy(let old): .copied(from: old)
    default: nil
    }
  }
}

extension EnvironmentValues {
  /// The locations of the tool call around each ``DiffView`` in this view,
  /// which give a relative path of a patch its absolute file. ``ToolCallView``
  /// sets them for the diffs of its body. They are empty for a diff on its
  /// own.
  @Entry var diffFileLocations: [ToolCallLocationChips.Location] = []
}
