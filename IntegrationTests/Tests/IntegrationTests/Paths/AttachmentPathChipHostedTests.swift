#if DEBUG
  @testable import AgentViewKit
  import EditorTestSupport
  import SwiftUI
  import Testing

  /// The files of the composer and the headers of a file are the one path
  /// chip (^n40rcvd, ^21ja05j).
  @Suite(.serialized, .hostedSerially) @MainActor struct AttachmentPathChipHostedTests {
    /// Two files with one name in two folders.
    static let first = AgentViewKit.Attachment(url: URL(filePath: "/Users/sample/one/README.md"))
    static let second = AgentViewKit.Attachment(url: URL(filePath: "/Users/sample/two/README.md"))

    @Test func theComposerRowShowsTheChipOfEachFileWithItsWholePath() {
      let harness = HostedViewHarness(size: CGSize(width: 480, height: 80)) {
        AttachmentChips(attachments: .constant([Self.first, Self.second]))
      }
      defer { harness.close() }
      harness.render()
      let elements = harness.accessibilityElements()
      let values = elements.compactMap(\.value)

      #expect(values.contains(Self.first.url.path(percentEncoded: false)))
      #expect(values.contains(Self.second.url.path(percentEncoded: false)))
      #expect(elements.filter { $0.label == "README.md" }.count == 2)
      #expect(elements.allSatisfy { $0.label?.contains("…") != true && $0.value?.contains("…") != true })
    }

    @Test func aCodeBlockOfAFileHoldsItsPathChipAndOneOfNoFileHoldsNone() {
      let path = "/Users/sample/Sources/Main.swift"
      let withFile = HostedViewHarness(size: CGSize(width: 480, height: 200)) {
        CodeBlockView(code: "let a = 1", language: "swift", filename: "Main.swift", file: URL(filePath: path))
      }
      defer { withFile.close() }
      withFile.render()
      let without = HostedViewHarness(size: CGSize(width: 480, height: 200)) {
        CodeBlockView(code: "let a = 1", language: "swift")
      }
      defer { without.close() }
      without.render()

      #expect(withFile.accessibilityElements().contains { $0.value == path })
      #expect(!without.accessibilityElements().contains { $0.value?.hasPrefix("/") == true })
    }

    @Test func theBlockHeaderOfTheInspectorHasTheWholePathOfItsFile() {
      let harness = HostedViewHarness(size: CGSize(width: 320, height: 300)) {
        AttachmentInspector(Self.first)
      }
      defer { harness.close() }
      harness.render()
      let title = harness.element(identifier: AttachmentInspector.nameIdentifier(of: Self.first))

      #expect(title != nil)
      #expect(harness.accessibilityElements().contains { $0.value == Self.first.url.path(percentEncoded: false) })
    }
  }
#endif
