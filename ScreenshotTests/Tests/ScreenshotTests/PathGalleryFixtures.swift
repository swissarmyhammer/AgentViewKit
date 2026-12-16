@testable import AgentViewKit
import EditorStyle
import SwiftUI

/// The "Paths" section of the review gallery (^v7fsmy7): one row for each
/// place of the kit that shows a path (``PathPlace``), with the same folder
/// and the same file in each row, at a wide column and at a narrow column in
/// which the name does not fit. A person sees at once which place is not the
/// path chip.
@MainActor
enum PathGalleryFixtures {
  /// A column of the gallery: its image name and the width of its places.
  nonisolated struct Column: Sendable {
    /// The name of the image.
    let name: String

    /// The width of the column that each place gets, in points.
    let width: CGFloat

    /// The size of the image, in points.
    @MainActor var size: CGSize { CGSize(width: width + 2 * EditorStyle.default.tile.margin, height: PathGalleryFixtures.height) }
  }

  /// The wide column and the narrow column.
  nonisolated static let columns = [
    Column(name: "paths-wide", width: PathPlace.wideWidth),
    Column(name: "paths-narrow", width: PathPlace.narrowWidth),
  ]

  /// The height of each image, in points.
  nonisolated static let height: CGFloat = 900

  /// The rows: the name of each place, then its folder and its file.
  ///
  /// - Parameter width: The width of the column of each place.
  /// - Returns: The view of the column.
  static func gallery(width: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: EditorStyle.default.tile.margin) {
      ForEach(PathPlace.all) { place in
        VStack(alignment: .leading, spacing: EditorStyle.default.spacing.xs) {
          Text(verbatim: place.name).font(.caption).foregroundStyle(.secondary)
          if place.showsFolders {
            row(place, place.subject(PathPlace.longFolder, true), width: width)
          }
          if place.showsFiles {
            row(place, place.subject(PathPlace.longFile, false), width: width)
          }
        }
      }
    }
    .padding(EditorStyle.default.tile.margin)
  }

  /// The height of the row of one path, in points: the chip, and nothing of
  /// the view around it, such as the renderer under the file chips of a diff.
  private static let rowHeight: CGFloat = 40

  /// One path in its place, in the column.
  private static func row(_ place: PathPlace, _ subject: PathPlace.Subject, width: CGFloat) -> some View {
    place.view(subject)
      .frame(width: width, height: rowHeight, alignment: .topLeading)
      .clipped()
  }
}
