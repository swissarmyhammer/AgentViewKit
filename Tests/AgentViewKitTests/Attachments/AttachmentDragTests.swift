import Foundation
import Testing
import UniformTypeIdentifiers

@testable import AgentViewKit

/// Tests for the drag of a file chip or an image out of a thread
/// (``AttachmentDrag``, HIG Drag and drop: "As much as possible, support drag
/// and drop throughout your app"; card ^twkd2yt).
///
/// A drag gives the item provider of the file. No test starts a drag.
@Suite struct AttachmentDragTests {
  /// A file of the tests.
  static let file = AgentViewKit.Attachment(url: URL(filePath: "/tmp/avk-drag/report.pdf"))

  /// A production change that fails this test: a drag of a file chip gives
  /// no file URL, so the Finder makes no copy of the file.
  @Test func theDragGivesTheFileURL() {
    let provider = AttachmentDrag.itemProvider(for: Self.file)

    #expect(provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier))
  }

  /// A production change that fails this test: the dragged item has no name,
  /// so a drop target names the file with a name of its own.
  @Test func theDragNamesTheFile() {
    #expect(AttachmentDrag.itemProvider(for: Self.file).suggestedName == "report.pdf")
  }
}
