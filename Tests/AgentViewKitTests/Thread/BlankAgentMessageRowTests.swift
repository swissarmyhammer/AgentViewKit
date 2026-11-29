import CoreGraphics
import FoundationModelsACP
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// An agent message whose text is empty or only white space draws no row
/// in the thread: no bubble, no header and no footer. An example is the
/// message that only carries the usage of a turn with no text, which the
/// agent sends, replays and forks with the other messages.
@MainActor @Suite struct BlankAgentMessageRowTests {
  /// A width of a row of the thread, in points.
  static let width: CGFloat = 400

  /// The height that the stand-in measure gives each text part, in points.
  static let textHeight: CGFloat = 40

  /// The usage object of a turn, as the agent sends it in `_meta`.
  static let usage = #"{"model": "m1", "outputTokens": 12, "durationMs": 900}"#

  /// The entries of a session whose transcript is the items, as the client
  /// folds the updates of a replay.
  ///
  /// - Parameter items: The items of the transcript.
  /// - Returns: The entries of the transcript, in order.
  private static func transcript(_ items: [PreviewTranscriptItem]) -> [TranscriptEntry] {
    SessionModel.preview(transcript: items).transcript
  }

  /// The whole `agent_message` update that ends a turn: its id, no content,
  /// and the usage of the turn in its `_meta`.
  ///
  /// - Parameter id: The message id.
  /// - Returns: The item.
  private static func usageMessage(id: String) throws -> PreviewTranscriptItem {
    try PreviewTranscriptItem.decodedUpdate(
      #"{"_meta": {"sah/turnUsage": \#(usage)}, "sessionUpdate": "agent_message", "messageId": "\#(id)"}"#)
  }

  /// The agent message entry with the message id `id`.
  ///
  /// - Parameters:
  ///   - id: The message id.
  ///   - transcript: The entries.
  /// - Returns: The entry.
  private static func agentMessage(_ id: String, in transcript: [TranscriptEntry]) throws -> AgentMessageEntry {
    let messages = transcript.compactMap { entry -> AgentMessageEntry? in
      guard case .agentMessage(let message) = entry, message.messageId?.rawValue == id else { return nil }
      return message
    }
    return try #require(messages.first)
  }

  @Test(arguments: ["", " ", "  \n\t "])
  func anAgentMessageOfWhiteSpaceDrawsNoRow(text: String) throws {
    let entry = try #require(Self.transcript([.agent(text)]).first)

    #expect(entry.drawsNoRow)
  }

  @Test func anAgentMessageWithTextDrawsARow() throws {
    let entry = try #require(Self.transcript([.agent(" Done. ")]).first)

    #expect(!entry.drawsNoRow)
  }

  @Test func aUserMessageOfWhiteSpaceDrawsARow() throws {
    let entry = try #require(Self.transcript([.user(" ")]).first)

    #expect(!entry.drawsNoRow)
  }

  @Test func theRowOfABlankAgentMessageHasNoHeight() throws {
    let entry = try #require(Self.transcript([.agent(" ")]).first)
    let content = TranscriptRowContent(entry: entry, isExpanded: false, footer: .messageActions)

    let height = TranscriptRowChrome.height(
      of: content, width: Self.width, metrics: TranscriptRowMetrics.probe()
    ) { _, _ in Self.textHeight }

    #expect(height == 0)
  }

  @Test func aReplayedUsageMessageWithANewIdDrawsNoRow() throws {
    let transcript = Self.transcript([.agent("Hello"), try Self.usageMessage(id: "turn-usage")])

    #expect(try TranscriptEntry.agentMessage(Self.agentMessage("turn-usage", in: transcript)).drawsNoRow)
  }

  @Test func aUsageMessageWithTheIdOfTheLastMessageKeepsItsTextAndItsRow() throws {
    let chunk = try PreviewTranscriptItem.decodedUpdate(
      #"""
      {"sessionUpdate": "agent_message_chunk", "messageId": "a1", "content": {"type": "text", "text": "Hello"}}
      """#)
    let transcript = Self.transcript([chunk, try Self.usageMessage(id: "a1")])
    let message = try Self.agentMessage("a1", in: transcript)

    #expect(
      [InspectionText.text(of: message.content), String(TurnUsage.extract(from: message.meta)?.outputTokens ?? 0)]
        == ["Hello", "12"])
  }

  @Test func aReplayedUsageMessageWithANewIdKeepsTheUsage() throws {
    let transcript = Self.transcript([.agent("Hello"), try Self.usageMessage(id: "turn-usage")])

    #expect(TurnUsage.extract(from: try Self.agentMessage("turn-usage", in: transcript).meta)?.outputTokens == 12)
  }
}
