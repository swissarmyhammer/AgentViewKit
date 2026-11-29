import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// An agent message whose text is empty or only white space draws no row
/// in the thread (``TranscriptEntry/drawsNoRow``). Thus the minimap shows no
/// tick for it, and Copy Thread writes no section for it.
@MainActor @Suite struct BlankAgentMessageMarkTests {
  /// The entries of a session whose transcript is the items, as the client
  /// folds the updates of a replay.
  ///
  /// - Parameter items: The items of the transcript.
  /// - Returns: The entries of the transcript, in order.
  private static func transcript(_ items: [PreviewTranscriptItem]) -> [TranscriptEntry] {
    SessionModel.preview(transcript: items).transcript
  }

  @Test func theMinimapShowsNoTickForABlankAgentMessage() {
    let transcript = Self.transcript([.user("Question"), .agent(" \n "), .agent("Answer")])

    #expect(
      ThreadMinimapView.tickEntries(of: transcript).map(\.rowKey)
        == [transcript[0].rowKey, transcript[2].rowKey])
  }

  @Test func aScrubToTheEndOfTheMinimapGoesToTheLastRow() throws {
    let transcript = Self.transcript([.user("Question"), .agent("Answer"), .agent(" ")])
    let ticks = ThreadMinimapView.tickEntries(of: transcript)

    let position = try #require(ThreadMinimapView.position(atFraction: 1, count: ticks.count))

    #expect(ticks[position].rowKey == transcript[1].rowKey)
  }

  @Test func copyThreadWritesNoSectionForABlankAgentMessage() {
    let withBlank = SessionModel.preview(transcript: [.user("Question"), .agent(" \n ")])
    let withoutBlank = SessionModel.preview(transcript: [.user("Question")])

    #expect(AgentCommandTarget.plainText(of: withBlank) == AgentCommandTarget.plainText(of: withoutBlank))
  }

  @Test func copyThreadHasNoTextForATranscriptOfBlankAgentMessages() {
    let transcript = Self.transcript([.agent(" "), .agent("\n")])

    #expect(!ThreadExporter.hasMessageText(in: transcript))
  }
}
