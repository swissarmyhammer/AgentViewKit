import AppKit
import EditorSwiftUI
import Testing
import UniformTypeIdentifiers

@testable import AgentViewKit

/// The one file type icon of the path chip (card ^c6v56hp): the icon of the
/// type that Finder shows, the same in each place.
@MainActor @Suite struct FileTypeIconTests {
  /// The bytes of an image, to compare two icons.
  private static func bytes(_ icon: PathChip.Icon) -> Data? {
    guard case .image(let image) = icon else { return nil }
    return image.tiffRepresentation
  }

  @Test func theTypeComesFromTheExtensionAndAFolderIsAFolder() {
    #expect(FileTypeIcon.type(of: "/a/b/Main.swift", isFolder: false) == .swiftSource)
    #expect(FileTypeIcon.type(of: "/a/b/picture.png", isFolder: false) == .png)
    #expect(FileTypeIcon.type(of: "/a/b/Name.swift", isFolder: true) == .folder)
    #expect(FileTypeIcon.type(of: "/a/b/noextension", isFolder: false) == .data)
  }

  @Test func aSwiftFileAPngAndAFolderHaveThreeIcons() {
    let swift = Self.bytes(FileTypeIcon.icon(path: "/nowhere/Main.swift", isFolder: false, kind: .document))
    let png = Self.bytes(FileTypeIcon.icon(path: "/nowhere/picture.png", isFolder: false, kind: .document))
    let folder = Self.bytes(FileTypeIcon.icon(path: "/nowhere/Folder", isFolder: true, kind: .folder))

    #expect(swift != nil && png != nil && folder != nil)
    #expect(swift != png)
    #expect(swift != folder)
    #expect(png != folder)
  }

  @Test func theSameTypeHasTheSameIconInEachPlace() throws {
    let chip = AgentPathChip(path: "/nowhere/A.swift", isFolder: false)
    let other = AgentPathChip(path: "/elsewhere/B.swift", isFolder: false)

    #expect(Self.bytes(chip.icon) == Self.bytes(other.icon))
    #expect(Self.bytes(chip.icon) == Self.bytes(try #require(FileTypeIcon.icon(path: "/c/C.swift", isFolder: false))))
  }

  @Test func theFileOfAChangeWearsTheBadgeOfItsChange() {
    let plain = Self.bytes(AgentPathChip(path: "a/Main.swift", isFolder: false).icon)
    let added = AgentPathChip(path: "a/Main.swift", kind: .added).icon
    let deleted = AgentPathChip(path: "a/Main.swift", kind: .deleted).icon

    #expect(Self.bytes(added) != plain)
    #expect(Self.bytes(added) != Self.bytes(deleted))
  }

  @Test func onlyAChangeHasABadge() {
    #expect(FileTypeIcon.Badge(kind: .document) == nil)
    #expect(FileTypeIcon.Badge(kind: .folder) == nil)
    #expect(FileTypeIcon.Badge(kind: .renamed) == .renamed)
  }
}
