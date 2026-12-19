import AgentViewKitTestSupport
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

  /// A production change that fails this test: a chip of a file that does
  /// not exist, such as the failed chip of a blob, is a drag source.
  @Test func aMissingFileCannotBeDragged() {
    #expect(!AttachmentDrag.canDrag(Self.file))
  }

  /// A production change that fails this test: a web address is a drag
  /// source, and a drop target gets a link where it expects a file.
  @Test func aWebAddressCannotBeDragged() throws {
    let web = AgentViewKit.Attachment(url: try #require(URL(string: "https://example.com/report.pdf")))

    #expect(!AttachmentDrag.canDrag(web))
  }

  /// A production change that fails this test: an existing local file can
  /// no longer be dragged.
  @Test func anExistingFileCanBeDragged() throws {
    let folder = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { folder.remove() }
    let existing = try AttachmentFixtures.attachment(named: "report.pdf", in: folder)

    #expect(AttachmentDrag.canDrag(existing))
  }

  /// A production change that fails this test: the document of a file in a
  /// save of several files has no name of its own, so the folder panel
  /// writes the files under one default name.
  @Test func theDocumentOfAFileKeepsTheNameOfTheFile() throws {
    let folder = try TemporaryFolder(prefix: TestFolderPrefix.agentViewKit)
    defer { folder.remove() }
    let existing = try AttachmentFixtures.attachment(named: "report.pdf", in: folder)

    #expect(try AttachmentDocument(url: existing.url).makeWrapper().preferredFilename == "report.pdf")
  }
}
