#if DEBUG
  @testable import AgentViewKit
  import EditorTestSupport
  import SwiftUI
  import Testing

  /// The chip of a path shows the one file type icon, also squeezed to its
  /// icon (card ^c6v56hp).
  @Suite(.serialized, .hostedSerially) @MainActor struct FileTypeIconHostedTests {
    /// The picture of the chip of `path` in a column of `width`.
    private static func picture(of path: String, width: CGFloat) -> Data? {
      let renderer = ImageRenderer(
        content: AgentPathChip(path: path, isFolder: false)
          .frame(width: width, height: 40, alignment: .leading))
      renderer.scale = 2
      return renderer.nsImage?.tiffRepresentation
    }

    @Test func aSwiftFileAndAPngDrawTwoIconsAlsoWhenSqueezedToTheIcon() {
      let narrow = PathPlace.narrowWidth
      let swift = Self.picture(of: "/Users/sample/a/Main.swift", width: narrow)
      let png = Self.picture(of: "/Users/sample/a/Main.png", width: narrow)

      #expect(swift != nil && png != nil)
      #expect(swift != png)
    }

    @Test func theSameFileDrawsTheSameIconInTwoPlacesAndAFileDiffersFromAFolder() {
      let narrow = PathPlace.narrowWidth
      let first = Self.picture(of: "/Users/sample/a/Main.swift", width: narrow)
      let second = Self.picture(of: "/Users/sample/b/Other.swift", width: narrow)
      let folder = ImageRenderer(
        content: AgentPathChip(path: "/Users/sample/a/Sources", isFolder: true)
          .frame(width: narrow, height: 40, alignment: .leading))
      folder.scale = 2

      #expect(first != nil && second != nil)
      #expect(first == second)
      #expect(first != folder.nsImage?.tiffRepresentation)
    }
  }
#endif
