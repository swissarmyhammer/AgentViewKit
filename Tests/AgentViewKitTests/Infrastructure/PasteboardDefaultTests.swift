import Foundation
import Testing

@testable import AgentViewKit

/// Tests for the default `copyURLs(_:)` of a ``AgentViewKit/Pasteboard`` of
/// a host that writes text only (card ^twkd2yt).
///
/// A host conformer of the protocol gives `copyText(_:)` alone, and still
/// compiles: the protocol extension copies the URLs as text.
@Suite @MainActor struct PasteboardDefaultTests {
  /// A pasteboard of a host that keeps the last copied text.
  final class TextPasteboard: AgentViewKit.Pasteboard {
    /// The last copied text, or `nil`.
    private(set) var text: String?

    func copyText(_ text: String) {
      self.text = text
    }
  }

  /// A production change that fails this test: a pasteboard that writes
  /// text only gets no text from a Copy of files.
  @Test func aTextPasteboardGetsEachURLOnALineOfItsOwn() throws {
    let pasteboard = TextPasteboard()
    let web = try #require(URL(string: "https://example.com/report.pdf"))

    pasteboard.copyURLs([URL(filePath: "/tmp/avk-pasteboard/a b.txt"), web])

    #expect(pasteboard.text == "/tmp/avk-pasteboard/a b.txt\nhttps://example.com/report.pdf")
  }
}
