import AppKit
import EditorCommands
import EditorStyle
import EditorTestSupport
import EditorSwiftUI
import SwiftUI
import Testing

@testable import AgentViewKit

/// The content inset of a row of an ``AgentRowList`` is public
/// (``AgentRowDensity/rowInsets(in:)``), so a host can line up a view, such
/// as a breadcrumb, with the content of the rows (Testudo ^1fx1phw). The
/// tests lay out a list in a window that is never ordered in
/// (``ControlProbe``) and read the frames of a row and of its content.
@MainActor @Suite struct AgentRowDensityInsetTests {
  /// The scope of the list of the tests.
  static let scope = AgentRowListScope(list: FocusSegment(kind: "insetList"), rowKind: "insetRow")

  /// The identifier of the content of the row.
  static let contentIdentifier = "inset-row-content"

  /// The most distance between two edges that the tests count as one, in
  /// points. An accessibility frame is in whole points.
  static let tolerance: CGFloat = 1

  /// A production change that fails this test: the row puts its content at
  /// another inset than the inset that ``AgentRowDensity/rowInsets(in:)``
  /// gives, so a host that lines up with the public value is off.
  @Test(arguments: [AgentRowDensity.compact, .regular])
  func theRowPutsItsContentAtThePublicInset(density: AgentRowDensity) async throws {
    // The row merges its content into one accessibility element, so the
    // content reports its own frame in the window with a geometry reader.
    let content = ContentFrame()
    let list = AgentRowList(["first"], id: \.self, scope: Self.scope, density: density) { _ in
      GeometryReader { proxy in
        let _ = content.record(proxy.frame(in: .global))
        Color.clear
      }
      .frame(height: 16)
    }
    let rowFrame = await ControlProbe.host(list) { hosting in
      let elements = accessibilityElements(
        identifiedAs: Self.scope.rowIdentifier(for: "first"), under: hosting, includingScrollAreas: true)
      return elements.count == 1 ? elements.first.flatMap(accessibilityFrame(of:)) : nil
    }
    let row = try #require(rowFrame)
    let frame = try #require(content.frame)
    let insets = density.rowInsets(in: .default)

    #expect(abs((frame.minX - row.minX) - insets.leading) <= Self.tolerance, "row \(row) content \(frame)")
    #expect(abs((row.maxX - frame.maxX) - insets.trailing) <= Self.tolerance, "row \(row) content \(frame)")
    #expect(abs(row.height - frame.height - insets.top - insets.bottom) <= Self.tolerance, "row \(row) content \(frame)")
  }
}

/// The last frame of the content of a row in the window.
@MainActor final class ContentFrame {
  /// The frame, or `nil` before the first layout.
  private(set) var frame: CGRect?

  /// Records a frame.
  func record(_ frame: CGRect) {
    self.frame = frame
  }
}
