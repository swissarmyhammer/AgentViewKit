// The height of an expanded tool call with nothing to show.
import AppKit
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// An expanded tool call with no input, no content and no output has the
/// height of its header only (the user, 2026-12-06): its card is as tall as
/// the card of a collapsed call, with no empty strip below the header.
@MainActor @Suite struct ToolCallEmptyBodyTests {
  /// The most difference between two heights that the tests count as one,
  /// in points.
  static let tolerance: CGFloat = 0.5

  /// The width of the layout.
  static let width: CGFloat = 400

  /// A tool call with a title only.
  static func entry() throws -> ToolCallEntry {
    try #require(
      PreviewFixtures.entry(.toolCall(title: "Read Parser.swift", kind: .read, status: .completed), as: ToolCallEntry.self))
  }

  /// The height of the view of a call at ``width``.
  ///
  /// - Parameters:
  ///   - entry: The tool call entry.
  ///   - isExpanded: Whether the call is expanded.
  /// - Returns: The height.
  static func height(of entry: ToolCallEntry, isExpanded: Bool) -> CGFloat {
    let view = ToolCallView(entry: entry)
      .environment(\.expandedBlocksStore, ExpandedBlocksStore(defaultExpanded: { _ in isExpanded }))
      .frame(width: width)
    return NSHostingView(rootView: view).fittingSize.height
  }

  /// The height that the chrome rule gives the row of a call at ``width``.
  ///
  /// - Parameters:
  ///   - entry: The tool call entry.
  ///   - isExpanded: Whether the call is expanded.
  /// - Returns: The height.
  static func ruleHeight(of entry: ToolCallEntry, isExpanded: Bool) throws -> CGFloat {
    try #require(
      TranscriptRowChrome.height(
        of: TranscriptRowContent(entry: .toolCall(entry), isExpanded: isExpanded), width: width,
        metrics: TranscriptRowMetrics.probe()
      ) { _, _ in .zero })
  }

  /// A production change that fails this test: an expanded call with
  /// nothing to show keeps an empty body below its header, so a tile gap
  /// makes its card taller than the card of a collapsed call.
  @Test func anExpandedCallWithNothingToShowHasTheHeightOfACollapsedCall() throws {
    let entry = try Self.entry()

    let expanded = Self.height(of: entry, isExpanded: true)
    let collapsed = Self.height(of: entry, isExpanded: false)

    #expect(abs(expanded - collapsed) <= Self.tolerance, "expanded \(expanded) collapsed \(collapsed)")
  }

  /// A production change that fails this test: the chrome rule of an
  /// expanded call with no body part adds a tile gap, so the height cache
  /// gives the row another height than the real row has.
  @Test(arguments: [true, false])
  func theChromeRuleOfACallWithNothingToShowHasTheHeightOfTheRealRow(isExpanded: Bool) throws {
    let entry = try Self.entry()

    let rule = try Self.ruleHeight(of: entry, isExpanded: isExpanded)
    let real = Self.height(of: entry, isExpanded: isExpanded)

    #expect(abs(rule - real) <= Self.tolerance, "rule \(rule) real \(real)")
  }
}
