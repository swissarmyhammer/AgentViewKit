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

  /// The height of each image, in points: the margins, then for each place its
  /// caption and one row for each path it shows (``PathPlace/kinds``).
  @MainActor static var height: CGFloat {
    let margin = EditorStyle.default.tile.margin
    let gap = EditorStyle.default.spacing.xs
    let captionHeight: CGFloat = 20
    let places = PathPlace.all.reduce(CGFloat(0)) { total, place in
      total + captionHeight + CGFloat(place.kinds.count) * (rowHeight(of: place) + gap) + margin
    }
    return 2 * margin + places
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
            row(place, place.subject(folder, true), width: width)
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
  static let chipRowHeight: CGFloat = 40

  /// The height of the row of a place whose view has more than the chip: a
  /// card, a block with a header, a terminal, a diff or an inspector.
  private static let tallRowHeight: CGFloat = 150

  /// The height of the row of the attachment inspector, which has a title, a
  /// row of buttons and the preview under the chip.
  private static let inspectorRowHeight: CGFloat = 440

  /// The places of the table whose view is more than the chip.
  private static let tallPlaces: Set<String> = [
    "attachment-view-chip", "attachment-inspector-title", "code-block-file", "diff-file", "diff-file-of-a-call",
    "source-file", "terminal-working-directory", "permission-command-folder", "permission-tool-call-location",
  ]

  /// The height of the rows of `place`, in points.
  static func rowHeight(of place: PathPlace) -> CGFloat {
    if place.name == "attachment-inspector-title" { return inspectorRowHeight }
    return tallPlaces.contains(place.name) ? tallRowHeight : chipRowHeight
  }

  /// One path in its place, in the column.
  private static func row(_ place: PathPlace, _ subject: PathPlace.Subject, width: CGFloat) -> some View {
    place.view(subject)
      .frame(width: width, height: Self.rowHeight(of: place), alignment: .topLeading)
      .clipped()
  }
}
