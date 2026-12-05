import AppKit
import EditorCommands
import EditorStyle
import EditorTestSupport
import SwiftUI
import Testing

@testable import AgentViewKit

/// A section header that follows another section has a larger space above
/// it, so it reads as the start of a new section and not as a part of the
/// row above it (Testudo ^dq8av7j). The first header and the space between
/// two rows do not change. The tests lay out a list of two sections in a
/// window that is never ordered in (``ControlProbe``) and read the frames of
/// the headers and the rows.
@MainActor @Suite struct AgentRowSectionSpaceTests {
  /// The scope of the list of the tests.
  static let scope = AgentRowListScope(list: FocusSegment(kind: "spaceList"), rowKind: "spaceRow")

  /// The two sections: two built-in rows, then one user row.
  static let sections = [
    AgentRowSection(id: "builtin", title: "Built-in", items: ["first", "second"]),
    AgentRowSection(id: "user", title: "User", items: ["third"]),
  ]

  /// The most distance between two edges that the tests count as one, in
  /// points. An accessibility frame is in whole points.
  static let tolerance: CGFloat = 1

  /// The size of the layout.
  static let size = CGSize(width: 320, height: 400)

  /// The frames of the headers and the rows, by identifier, in the
  /// accessibility frame of the screen, where y grows upward.
  static func frames(density: AgentRowDensity) async -> [String: CGRect] {
    let list = AgentRowList(sections: sections, id: \.self, scope: scope, density: density) { id in
      Text(verbatim: id)
    }
    let identifiers =
      sections.map { AgentRowSectionHeader.identifier(for: $0.id) }
      + ["first", "second", "third"].map { scope.rowIdentifier(for: $0) }
    return await ControlProbe.host(list, size: size) { hosting in
      var frames: [String: CGRect] = [:]
      for identifier in identifiers {
        let elements = accessibilityElements(identifiedAs: identifier, under: hosting, includingScrollAreas: true)
        if elements.count == 1, let frame = elements.first.flatMap(accessibilityFrame(of:)) {
          frames[identifier] = frame
        }
      }
      return frames
    }
  }

  /// A production change that fails this test: the header of the second
  /// section stands one row spacing under the last row of the first
  /// section, so it reads as a part of that row.
  @Test(arguments: [AgentRowDensity.compact, .regular])
  func aHeaderAfterASectionHasTheSectionSpaceAboveIt(density: AgentRowDensity) async throws {
    let frames = await Self.frames(density: density)
    let lastRow = try #require(frames[Self.scope.rowIdentifier(for: "second")])
    let header = try #require(frames[AgentRowSectionHeader.identifier(for: "user")])
    let expected = density.rowSpacing(in: .default) + EditorStyle.default.spacing.l

    #expect(abs((lastRow.minY - header.maxY) - expected) <= Self.tolerance, "row \(lastRow) header \(header)")
  }

  /// A production change that fails this test: the larger space also goes
  /// between two rows of a section.
  @Test(arguments: [AgentRowDensity.compact, .regular])
  func theSpaceBetweenTwoRowsDoesNotChange(density: AgentRowDensity) async throws {
    let frames = await Self.frames(density: density)
    let first = try #require(frames[Self.scope.rowIdentifier(for: "first")])
    let second = try #require(frames[Self.scope.rowIdentifier(for: "second")])

    #expect(abs((first.minY - second.maxY) - density.rowSpacing(in: .default)) <= Self.tolerance)
  }

  /// A production change that fails this test: the first header of the
  /// list also gets the larger space above it.
  @Test(arguments: [AgentRowDensity.compact, .regular])
  func theFirstHeaderHasNoSpaceAboveIt(density: AgentRowDensity) async throws {
    let first = density.headerInsets(in: .default, followsASection: false)

    #expect(first.top == 0)
  }
}
