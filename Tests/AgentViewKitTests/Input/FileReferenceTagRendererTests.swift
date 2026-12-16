@testable import AgentViewKit
import EditorSwiftUI
import Foundation
import Testing

/// The token of an accepted `@file` reference is the path chip of the file
/// (^cxb9nax), and the completion row of the file has the icon of that chip.
@MainActor @Suite struct FileReferenceTagRendererTests {
  static let root = URL(filePath: "/Users/dev/project", directoryHint: .isDirectory)

  @Test func theTokenHoldsTheWholePathOfTheReference() {
    let path = FileReferenceTagRenderer.absolutePath(of: "@Sources/Parser/Lexer.swift", root: Self.root)

    #expect(path == "/Users/dev/project/Sources/Parser/Lexer.swift")
  }

  @Test func aRootWithATrailingSeparatorGivesNoDoubleSeparator() {
    let root = URL(filePath: "/Users/dev/project/")

    #expect(FileReferenceTagRenderer.absolutePath(of: "@a.txt", root: root) == "/Users/dev/project/a.txt")
  }

  @Test func aReferenceWithNoRootKeepsThePathAsTyped() {
    #expect(FileReferenceTagRenderer.absolutePath(of: "@a/b.txt", root: nil) == "a/b.txt")
  }

  @Test func aReferenceThatEndsWithASeparatorIsAFolder() {
    let path = FileReferenceTagRenderer.absolutePath(of: "@Sources/", root: Self.root)

    #expect(AgentPathChip.kind(ofPath: path, isFolder: nil) == .folder)
  }
}
