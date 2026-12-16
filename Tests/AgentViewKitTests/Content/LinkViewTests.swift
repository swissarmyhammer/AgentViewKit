import AppKit
import EditorTestSupport
import FoundationModelsACP
import SwiftUI
import Testing

@testable import AgentViewKit

/// The card of a resource link block: EditorKit's `EditorLink`, which opens
/// its URL through the `openURL` action of the environment
/// (Docs/decisions/focus-audit.md, "Raw controls").
///
/// Each test lays out the card in a window that is never ordered in
/// (``ControlProbe``), and reads its accessibility element.
@MainActor @Suite struct LinkViewTests {
  /// The name of the link of each test.
  static let linkName = "Swift Book"

  /// The URI of the link of each test.
  static let linkURI = "https://example.com/swift-book"

  /// The view of the link of each test.
  static var view: LinkView {
    LinkView(link: FoundationModelsACP.ResourceLink(name: linkName, uri: linkURI))
  }

  /// A production change that fails this test: the card is a plain system
  /// `Button` in place of the EditorKit `EditorLink`, so VoiceOver reads a
  /// button and not a link.
  @Test func theCardIsALink() async {
    let role = await ControlProbe.read(LinkView.cardIdentifier, in: Self.view, accessibilityRole(of:))

    #expect(role == NSAccessibility.Role.link.rawValue)
  }

  /// A production change that fails this test: a link to a local file reads
  /// as a web link, so the file has no chip and no file scope (^vh7p0fm).
  @Test func aFileUrlAndAnAbsolutePathAreLocalPaths() {
    func path(_ uri: String) -> String? { FoundationModelsACP.ResourceLink(name: "n", uri: uri).localPath }

    #expect(path("file:///Users/sample/My%20Notes/a.md") == "/Users/sample/My Notes/a.md")
    #expect(path("/Users/sample/a.md") == "/Users/sample/a.md")
    #expect(path(Self.linkURI) == nil)
    #expect(path("not a url") == nil)
  }
}
