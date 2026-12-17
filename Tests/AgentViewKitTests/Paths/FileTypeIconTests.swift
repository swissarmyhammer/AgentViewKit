import EditorSwiftUI
import Testing
import UniformTypeIdentifiers

@testable import AgentViewKit

/// The one file type icon of the path chip (card ^c6v56hp): the icon of the
/// type that Finder shows, the same in each place. The tests read what the
/// rule decides (the file, the type and the badge an icon is built from), and
/// never the pixels of an image.
@MainActor @Suite struct FileTypeIconTests {
  @Test func theTypeComesFromTheExtensionAndAFolderIsAFolder() {
    #expect(FileTypeIcon.type(of: "/a/b/Main.swift", isFolder: false) == .swiftSource)
    #expect(FileTypeIcon.type(of: "/a/b/picture.png", isFolder: false) == .png)
    #expect(FileTypeIcon.type(of: "/a/b/Name.swift", isFolder: true) == .folder)
    #expect(FileTypeIcon.type(of: "/a/b/noextension", isFolder: false) == .data)
  }

  @Test func theFileOfAnIconIsTheAbsolutePathAsAFileOrAFolder() {
    #expect(FileTypeIcon.fileURL(path: "/a/Main.swift", isFolder: false)?.hasDirectoryPath == false)
    #expect(FileTypeIcon.fileURL(path: "/a/Folder", isFolder: true)?.hasDirectoryPath == true)
    #expect(FileTypeIcon.fileURL(path: "a/relative.swift", isFolder: false) == nil)
  }

  @Test func aSwiftFileAPngAndAFolderAreBuiltFromThreeTypes() {
    let swift = AgentPathChip.iconSource(path: "/nowhere/Main.swift", isFolder: false)
    let png = AgentPathChip.iconSource(path: "/nowhere/picture.png", isFolder: false)
    let folder = AgentPathChip.iconSource(path: "/nowhere/Folder", isFolder: true)

    #expect([swift.type, png.type, folder.type] == [.swiftSource, .png, .folder])
    #expect(folder.url?.hasDirectoryPath == true)
  }

  @Test func theSameTypeIsTheSameIconSourceInEachPlace() {
    let chip = AgentPathChip.iconSource(path: "/nowhere/A.swift", isFolder: false)
    let other = AgentPathChip.iconSource(path: "/elsewhere/B.swift", isFolder: false)
    let hook = FileTypeIcon.source(path: "/c/C.swift", isFolder: false, kind: .document)

    #expect(chip.type == other.type && chip.badge == other.badge)
    #expect(chip.type == hook.type && chip.badge == hook.badge)
  }

  @Test func everyPlaceGivesAnImageIcon() {
    for icon in [
      AgentPathChip.icon(path: "/nowhere/A.swift", isFolder: false),
      AgentPathChip.icon(path: "a/Main.swift", kind: .added),
      FileTypeIcon.icon(path: "/c/C.swift", isFolder: false),
    ] {
      guard case .image = icon else {
        Issue.record("The icon is not the file type image.")
        continue
      }
    }
    #expect(FileTypeIcon.icon(path: "/c/C.swift", isFolder: false) != nil)
  }

  @Test func theFileOfAChangeIsBuiltWithTheBadgeOfItsChange() {
    let plain = AgentPathChip.iconSource(path: "a/Main.swift", isFolder: false)
    let added = AgentPathChip.iconSource(path: "a/Main.swift", kind: .added)
    let deleted = AgentPathChip.iconSource(path: "a/Main.swift", kind: .deleted)

    #expect(plain.badge == nil)
    #expect(added.badge == .added)
    #expect(deleted.badge == .deleted)
    #expect(added.type == plain.type)
  }

  @Test func onlyAChangeHasABadge() {
    #expect(FileTypeIcon.Badge(kind: .document) == nil)
    #expect(FileTypeIcon.Badge(kind: .folder) == nil)
    #expect(FileTypeIcon.Badge(kind: .renamed) == .renamed)
  }
}
