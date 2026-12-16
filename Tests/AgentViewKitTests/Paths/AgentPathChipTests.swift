import EditorSwiftUI
import Foundation
import Testing

@testable import AgentViewKit

/// The rules of ``AgentPathChip`` that need no window: the kind of a path,
/// and the file that the chip acts on.
@Suite struct AgentPathChipTests {
  @Test func aTrailingSeparatorMakesAFolder() {
    #expect(AgentPathChip.kind(ofPath: "/Users/sample/Sources/", isFolder: nil) == .folder)
  }

  @Test func aFolderThatExistsOnDiskIsAFolderWithNoTrailingSeparator() {
    #expect(AgentPathChip.kind(ofPath: NSTemporaryDirectory().trimmingSuffix("/"), isFolder: nil) == .folder)
  }

  @Test func aPathThatExistsNowhereIsADocument() {
    #expect(AgentPathChip.kind(ofPath: "/no/such/place/main.swift", isFolder: nil) == .document)
  }

  @Test func theHostsWordOnFolderBeatsTheFileSystem() {
    #expect(AgentPathChip.kind(ofPath: "/no/such/place", isFolder: true) == .folder)
    #expect(AgentPathChip.kind(ofPath: NSTemporaryDirectory(), isFolder: false) == .document)
  }

  @Test func aDirectoryURLMakesAFolderChip() {
    let url = URL(filePath: "/no/such/place", directoryHint: .isDirectory)

    #expect(AgentPathChip(url).kind == .folder)
  }

  @Test func theKindOfAChangeIsKeptForAFolderFreePath() {
    #expect(AgentPathChip(path: "/no/such/a.swift", kind: .added).kind == .added)
  }

  @Test func thePathOfAURLIsItsPathWithNoPercentEscapes() {
    #expect(AgentPathChip(URL(filePath: "/no/such/a b.swift")).path == "/no/such/a b.swift")
  }

  @Test func theChipActsOnTheFileOfItsPath() {
    #expect(AgentPathChip(path: "/no/such/a.swift").file?.url.path == "/no/such/a.swift")
  }

  @Test func aRelativePathHasNoFileToActOn() {
    #expect(AgentPathChip(path: "Board/Board.swift").file == nil)
  }
}
