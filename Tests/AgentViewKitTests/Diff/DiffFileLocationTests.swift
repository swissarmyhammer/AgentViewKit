#if DEBUG
  @testable import AgentViewKit
  import EditorDiff
  import FoundationModelsACP
  import Testing

  /// The files of an ACP diff, and the location paths that name them (card
  /// ^tgjr9xg). A tool call shows no location chip for a file that its diff
  /// shows, so the two must agree on which path names which file.
  @Suite struct DiffFileLocationTests {
    /// The relative path of the file of ``patch``.
    static let relativePath = "Sources/App.swift"

    /// A git patch that changes ``relativePath``.
    static let patch = """
      diff --git a/Sources/App.swift b/Sources/App.swift
      --- a/Sources/App.swift
      +++ b/Sources/App.swift
      @@ -1 +1 @@
      -let name = "old"
      +let name = "new"

      """

    /// The absolute path of the file of the structured change.
    static let absolutePath = "/project/Sources/new.swift"

    /// One structured change that adds ``absolutePath``.
    static let changes = [
      DiffChange(operation: .add(DiffPathChange(path: AbsolutePath(rawValue: absolutePath))))
    ]

    /// The one file of ``patch``.
    static var patchFile: DiffSummary.FileSummary {
      DiffSummary.FileSummary(path: relativePath, operation: .modify, hunks: [])
    }

    // MARK: - Files of a diff

    @Test func aDiffWithGitPatchTextGivesTheFilesOfThePatch() {
      let diff = FoundationModelsACP.Diff(changes: Self.changes, patch: DiffPatch(format: .gitPatch, text: Self.patch))

      #expect(DiffSummary.files(of: diff).map(\.path) == [Self.relativePath])
    }

    @Test func aDiffWithNoPatchTextGivesTheFilesOfItsChanges() {
      let diff = FoundationModelsACP.Diff(changes: Self.changes)

      #expect(DiffSummary.files(of: diff).map(\.path) == [Self.absolutePath])
    }

    // MARK: - Location paths

    @Test func theSamePathNamesTheFile() {
      let file = DiffSummary.FileSummary(path: Self.absolutePath, operation: .add, hunks: [])

      #expect(file.hasPath(Self.absolutePath))
    }

    @Test func anAbsolutePathThatEndsWithTheRelativePathNamesTheFile() {
      #expect(Self.patchFile.hasPath("/project/" + Self.relativePath))
    }

    @Test func aPathThatEndsInsideAFolderNameDoesNotNameTheFile() {
      #expect(!Self.patchFile.hasPath("/project/My" + Self.relativePath))
    }

    @Test func anotherAbsolutePathDoesNotNameAnAbsoluteFile() {
      let file = DiffSummary.FileSummary(path: Self.absolutePath, operation: .add, hunks: [])

      #expect(!file.hasPath("/other" + Self.absolutePath))
    }
  
    // MARK: - The file of a chip (^w8wdh4e)

    /// The location of the call that names ``relativePath``.
    static let location = ToolCallLocationChips.Location(
      path: "/Users/sample/project/" + relativePath, line: 12, identifier: "location-0")

    @Test func aRelativePatchPathWithALocationGivesTheAbsolutePathAndTheLine() throws {
      let found = try #require(Self.patchFile.location(in: [Self.location]))

      #expect(found.path == "/Users/sample/project/Sources/App.swift")
      #expect(found.line == 12)
      #expect(found.root == "/Users/sample/project")
    }

    @Test func aRelativePatchPathWithNoLocationHasNoFile() {
      #expect(Self.patchFile.location(in: []) == nil)
    }

    @Test func aRenameTellsItsOldPathAsAbsoluteWhenTheRootIsKnown() throws {
      let file = DiffSummary.FileSummary(
        path: Self.relativePath, operation: .rename(from: "Sources/Old.swift"), hunks: [])
      let found = try #require(file.location(in: [Self.location]))

      #expect(found.origin(of: file) == .renamed(from: "/Users/sample/project/Sources/Old.swift"))
      #expect(file.origin == .renamed(from: "Sources/Old.swift"))
    }

    @Test func aCopyTellsItsOldPath() {
      let file = DiffSummary.FileSummary(path: Self.absolutePath, operation: .copy(from: "/a/b.swift"), hunks: [])

      #expect(file.origin == .copied(from: "/a/b.swift"))
      #expect(Self.patchFile.origin == nil)
    }
  }
#endif
