import AppKit
import EditorCommands
import EditorCommandsUI
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The focus hold of a row of a thread, through the focus modifier of the
/// row (``TranscriptRowFocus``, card ^4knk5fz).
///
/// Each test shows one row of a fixture in a ``StaticRowHost``, with the
/// height cache of a thread, in the agent command scope of its session, as
/// ``AgentThreadView`` mounts the list. The host puts an item scope with the
/// segment of the row around the element of the row
/// (``FoundationModelsACPClient/TranscriptEntry/itemScopeSegment``). This
/// scope stays when the host makes the element again, so its focus stays
/// too, and the new row mounts while the focused path has its segment.
@MainActor @Suite struct TranscriptRowFocusTests {
  /// The row of a fixture at rest, in the command scope of its session and
  /// in an item scope with the segment of the row, with the keyboard focus
  /// in that item scope.
  ///
  /// - Returns: The host of the row.
  func focusedRowAtRest() async throws -> StaticRowHost {
    let host = await StaticRowHost.makeCached(.agentFenced, width: TranscriptStaticRowTests.widths[1])
    let segment = host.entry.itemScopeSegment
    let entry = host.entry
    host.hasCommandScope = true
    host.commandSystem = CommandSystem()
    host.hostModifiers = { AnyView($0.agentItemScope(segment, subject: entry)) }
    host.showAtRestAndSettle()
    try host.focus(scope: segment)
    try #require(host.textViewCount > 0, "the row is not real at rest")
    return host
  }

  /// A production change that fails this test: the row does not read the
  /// focused command path (the row has no ``TranscriptRowFocus``), or the
  /// focus modifier reads it only when it changes, not when the row mounts.
  /// Then a row that the list makes again while the rows move shows its
  /// static form, also while the keyboard focus is in its item scope.
  @Test func aRowMadeAgainWhileItHasTheFocusStaysRealWhileTheRowsMove() async throws {
    let host = try await focusedRowAtRest()

    host.enterWhileMoving()

    #expect(host.textViewCount > 0)
  }

  /// A production change that fails this test: the focus hold of the row
  /// stays after the focus leaves the item scope of the row, so the row
  /// mounts its editors in each later motion.
  @Test func aRowMadeAgainAfterTheFocusLeavesIsStaticWhileTheRowsMove() async throws {
    let host = try await focusedRowAtRest()

    try host.removeFocus()
    host.enterWhileMoving()

    #expect(host.textViewCount == 0)
  }
}
