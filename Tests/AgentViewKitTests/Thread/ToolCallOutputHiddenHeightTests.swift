import CoreGraphics
import SwiftUI
import Testing

@testable import AgentViewKit

/// The height cache of a thread under
/// ``SwiftUI/View/toolCallOutputHidden(_:)`` (card ^sb4pnc7): the chrome
/// rule of a tool call row with hidden output gives the height of the
/// mounted row. ``TranscriptRowCacheSetupTests`` checks that a change of the
/// value makes a new cache.
@MainActor @Suite struct ToolCallOutputHiddenHeightTests {
  /// The tool call rows of the fixtures: a read, an edit with a diff and a
  /// command with output. Each row is expanded, so with no hidden output
  /// each one shows a body.
  nonisolated static let toolCallRows: [TranscriptRowFixtures.Row] = [.toolCall, .diff, .commandOutput]

  /// A production change that fails this test: the chrome rule of a tool
  /// call with hidden output adds the body, or the height of the disclosure
  /// symbol, so the cached height is not the height of the mounted header.
  @Test(arguments: toolCallRows, TranscriptRowHeightBed.widths)
  func theCachedHeightOfACallWithHiddenOutputIsTheMountedHeight(
    row: TranscriptRowFixtures.Row, width: CGFloat
  ) async throws {
    let entry = try TranscriptRowHeightBed.entry([row.item])
    try await TranscriptRowHeightBed.expectCachedHeightMatchesTheMountedRow(
      entry, width: width, expanded: true, tolerance: TranscriptRowHeightBed.exactTolerance,
      toolCallOutputHidden: true)
  }
}
