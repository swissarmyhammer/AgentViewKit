@testable import AgentViewKit
import EditorStyle
import SwiftUI

/// The "Paths" section of the review gallery (^v7fsmy7): one row for each
/// place of the kit that shows a path (``PathPlace``), with the same folder
/// and the same file in each row, at a wide column and at a narrow column in
/// which the name does not fit. A person sees at once which place is not the
/// path chip.
///
/// The narrow column of a bare chip is ``PathPlace/narrowWidth``. The narrow
/// column of a place that is a card, a row, a header or an inspector is the
/// smallest width that the app gives it (``PathPlace/narrowColumnWidth``), so
/// the picture shows what a person can really get (^cs21kek). The caption of
/// each place names its width.
@MainActor
enum PathGalleryFixtures {
  /// A column of the gallery: its image name, and whether it is the narrow
  /// one.
  nonisolated struct Column: Sendable {
    /// The name of the image.
    let name: String

    /// Whether each place gets its narrow width, in place of the wide one.
    let isNarrow: Bool

    /// The width that `place` gets in this column, in points.
    @MainActor func width(of place: PathPlace) -> CGFloat {
      isNarrow ? place.narrowColumnWidth : PathPlace.wideWidth
    }

    /// The width of the image: the widest place of the column, with the
    /// margins, in points.
    @MainActor var size: CGSize {
      let widest = PathPlace.all.map(width(of:)).max() ?? PathPlace.wideWidth
      return CGSize(width: widest + PathGalleryFixtures.sides * EditorStyle.default.tile.margin, height: PathGalleryFixtures.height)
    }
  }

  /// The wide column and the narrow column.
  nonisolated static let columns = [
    Column(name: "paths-wide", isNarrow: false),
    Column(name: "paths-narrow", isNarrow: true),
  ]

  /// The number of sides of the image that have a margin: the margin is on
  /// both of the two edges of an axis.
  private static let sides: CGFloat = 2

  /// The height of the caption of a place, in points.
  private static let captionHeight: CGFloat = 20

  /// The height of each image, in points: the margins, then for each place its
  /// caption and one row for each path it shows (``PathPlace/kinds``).
  @MainActor static var height: CGFloat {
    let margin = EditorStyle.default.tile.margin
    let gap = EditorStyle.default.spacing.xs
    let places = PathPlace.all.reduce(CGFloat(0)) { total, place in
      total + PathGalleryFixtures.captionHeight + CGFloat(place.kinds.count) * (place.rowHeight + gap) + margin
    }
    return PathGalleryFixtures.sides * margin + places
  }

  /// The folder of the rows: the folder of ``PathPlace/longFolder`` made on
  /// disk under the temporary folder, because a chip finds a folder by looking
  /// at the disk when the place does not know it (the path chip and the
  /// composer token), and a folder that is not there would show the symbol of
  /// a document.
  static let folder: String = {
    let url = URL(
      filePath: "/tmp/PathGallery/Sources/Paths/A Folder With A Space",
      directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url.path(percentEncoded: false)
  }()

  /// Makes the connection of each place that has one, for the folder of the
  /// rows. The test calls it before it makes the images, and closes the
  /// connections with ``PathPlaceFixtures/closeAll()``.
  static func prepare() async throws {
    for place in PathPlace.all {
      try await place.prepare?(folder)
    }
  }

  /// The rows: the name of each place and its width, then its folder and its
  /// file.
  ///
  /// - Parameter column: The column of the image.
  /// - Returns: The view of the column.
  static func gallery(column: Column) -> some View {
    VStack(alignment: .leading, spacing: EditorStyle.default.tile.margin) {
      ForEach(PathPlace.all) { place in
        VStack(alignment: .leading, spacing: EditorStyle.default.spacing.xs) {
          Text(verbatim: caption(of: place, width: column.width(of: place)))
            .font(.caption).foregroundStyle(place.deviation == nil ? Color.secondary : Color.red)
          if place.showsFolders {
            row(place, place.subject(folder, true), width: column.width(of: place))
          }
          if place.showsFiles {
            row(place, place.subject(PathPlace.longFile, false), width: column.width(of: place))
          }
        }
      }
    }
    .padding(EditorStyle.default.tile.margin)
  }

  /// The caption of a place: its name, its width, and its deviation from the
  /// chip when it has one.
  private static func caption(of place: PathPlace, width: CGFloat) -> String {
    let deviation = place.deviation == nil ? "" : "  NOT THE CHIP YET"
    return "\(place.name)  \(Int(width)) pt\(deviation)"
  }

  /// One path in its place, in the column.
  private static func row(_ place: PathPlace, _ subject: PathPlace.Subject, width: CGFloat) -> some View {
    place.view(subject)
      .frame(width: width, height: place.rowHeight, alignment: .topLeading)
      .clipped()
  }
}
