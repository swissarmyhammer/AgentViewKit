import Foundation
import Testing

@testable import AgentViewKit

/// The kit shows no help text or how-to text in its standard states (the
/// user, through Testudo, 2026-12-04: "no help or how-to text in the UI").
@Suite @MainActor struct NoHelpTextTests {
  /// A production change that fails this test: the bar of an idle agent
  /// with no stop reason tells the user to send a message.
  @Test func theReadyBarShowsOnlyItsTitle() throws {
    let message = StateBanner.message(for: try StateBannerStopReasonTests.decodeState(#"{"state": "idle"}"#))

    #expect(message.title == "The agent is ready")
    #expect(message.explanation.isEmpty)
  }

  /// A production change that fails this test: the standard empty state of
  /// a conversation tells the user to send a message.
  @Test func theStandardEmptyStateShowsOnlyItsTitle() {
    let content = ConversationEmptyContent.standard

    #expect(content.title == "No Messages")
    #expect(content.markdown.isEmpty)
  }
}
