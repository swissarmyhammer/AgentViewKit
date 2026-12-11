@testable import AgentViewKit
import FoundationModelsACP
import Testing

/// Tests for the text of the tool call summary of a permission card (card
/// ^req2770): a readable name for the tool kind, and no raw id of the call.
/// No test shows a view.
@MainActor struct PermissionToolCallSummaryTests {
  @Test func aKnownToolKindShowsItsReadableName() {
    #expect(PermissionView.kindName(.execute) == "Execute")
  }

  @Test func aToolKindThatTheKitDoesNotKnowShowsNoName() {
    #expect(PermissionView.kindName(.unknown("x_custom_kind")) == nil)
  }

  @Test func aToolCallWithATitleShowsItsTitle() {
    #expect(PermissionView.toolCallTitle("Read the file") == "Read the file")
  }

  @Test func aToolCallWithNoTitleShowsTheWordsToolCall() {
    #expect(PermissionView.toolCallTitle(nil) == "Tool call")
  }
}
