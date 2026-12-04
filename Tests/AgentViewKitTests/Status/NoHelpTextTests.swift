import Foundation
import Testing

@testable import AgentViewKit

/// The kit shows no help text or how-to text (the user, through Testudo,
/// 2026-12-04: "no help or how-to text in the UI"). A line under a title
/// stays only when it gives a fact that the title does not give.
@Suite @MainActor struct NoHelpTextTests {
  /// The JSON of each state of the bar, with the line that the bar must show
  /// under its title: empty, or a fact.
  nonisolated static let barLines: [(String, String)] = [
    (#"{"state": "running"}"#, ""),
    (#"{"state": "idle"}"#, ""),
    (#"{"state": "requires_action"}"#, ""),
    (#"{"state": "idle", "stopReason": "end_turn"}"#, ""),
    (#"{"state": "idle", "stopReason": "cancelled"}"#, ""),
    (#"{"state": "idle", "stopReason": "max_tokens"}"#, "The model used its maximum number of output tokens."),
    (#"{"state": "idle", "stopReason": "max_turn_requests"}"#, ""),
    (#"{"state": "idle", "stopReason": "refusal"}"#, ""),
    (#"{"state": "idle", "stopReason": "error"}"#, ""),
    (#"{"state": "idle", "stopReason": "_truncated"}"#, "The output stopped at the token limit."),
    (#"{"state": "idle", "stopReason": "_ended_in_reasoning"}"#, "The model did not write an answer after its reasoning."),
    (#"{"state": "idle", "stopReason": "_repeated"}"#, ""),
    (#"{"state": "idle", "stopReason": "_reasoning_limit"}"#, "The model used all of its reasoning tokens."),
    (#"{"state": "idle", "stopReason": "_error"}"#, ""),
    (#"{"state": "idle", "stopReason": "_no_output"}"#, ""),
    (#"{"state": "idle", "stopReason": "_stalled"}"#, "The model did not write text for too long."),
    (#"{"state": "idle", "stopReason": "_custom"}"#, "The agent sent the stop reason _custom."),
  ]

  /// A production change that fails this test: the bar of a state tells the
  /// user what to do, such as "Send a message to continue.", under its
  /// title.
  @Test(arguments: barLines)
  func eachBarShowsNoHelpText(json: String, line: String) throws {
    let message = StateBanner.message(for: try StateBannerStopReasonTests.decodeState(json))

    #expect(message.explanation == line)
  }

  /// A production change that fails this test: the bar of a state with a
  /// pending request tells the user to answer it.
  @Test func theBarOfAPendingRequestShowsNoHelpText() throws {
    let state = try StateBannerStopReasonTests.decodeState(#"{"state": "idle"}"#)

    #expect(StateBanner.message(for: state, hasPendingRequests: true).explanation.isEmpty)
  }

  /// A production change that fails this test: the standard empty state of
  /// a conversation tells the user to send a message.
  @Test func theStandardEmptyStateShowsOnlyItsTitle() {
    let content = ConversationEmptyContent.standard

    #expect(content.title == "No Messages")
    #expect(content.markdown.isEmpty)
  }

  /// A production change that fails this test: a reason of a command that
  /// cannot run tells the user what to do, and not the fact.
  @Test func theReasonOfAnEmptySendIsAFact() {
    #expect(AgentCommandTarget.reason(for: .send) == "The message is empty.")
  }
}
