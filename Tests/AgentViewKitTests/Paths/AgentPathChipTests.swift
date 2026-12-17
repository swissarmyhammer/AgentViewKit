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

  @Test func aFolderPathHasNoTrailingSeparatorInItsChip() {
    #expect(AgentPathChip(path: "/no/such/place/").path == "/no/such/place")
    #expect(AgentPathChip(path: "/no/such/place/").kind == .folder)
  }

  @Test func aDirectoryURLHasNoTrailingSeparatorInItsChip() {
    let chip = AgentPathChip(URL(filePath: "/no/such/place", directoryHint: .isDirectory))

    #expect(chip.path == "/no/such/place")
    #expect(chip.kind == .folder)
  }

  @Test func theRootKeepsItsSeparator() {
    #expect(AgentPathChip(path: "/").path == "/")
    #expect(AgentPathChip.wholePath("/") == "/")
  }

  @Test func theFileReferenceTokenOfAFolderHasNoTrailingSeparator() {
    #expect(AgentPathChip.wholePath("/no/such/place/") == "/no/such/place")
    #expect(AgentPathChip.wholePath("/no/such/a.swift") == "/no/such/a.swift")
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

  @Test func aChipWithNoOriginAddsNoLabelOfItsOwn() {
    #expect(AgentPathChip(path: "/no/such/a.swift", counts: .init(added: 3, removed: 1)).originLabel == nil)
  }

  @Test func aRenamedFileKeepsItsCountsInItsLabelAndAddsItsOrigin() {
    let chip = AgentPathChip(
      path: "/p/Lexer.swift", kind: .renamed, counts: .init(added: 3, removed: 1),
      origin: .renamed(from: "/p/Scanner.swift"))

    #expect(chip.originLabel == "3 added, 1 removed, renamed from Scanner.swift")
  }

  @Test func aRenamedFileWithNoCountsLabelsItsOriginAlone() {
    let chip = AgentPathChip(path: "/p/Lexer.swift", kind: .renamed, origin: .renamed(from: "/p/Scanner.swift"))

    #expect(chip.originLabel == "renamed from Scanner.swift")
  }

  @Test func aCopiedBinaryFileHasNoCountsInItsLabel() {
    let chip = AgentPathChip(
      path: "/p/a.png", kind: .binary, counts: .init(added: 3, removed: 1), origin: .copied(from: "/p/b.png"))

    #expect(chip.originLabel == "copied from b.png")
  }
}
