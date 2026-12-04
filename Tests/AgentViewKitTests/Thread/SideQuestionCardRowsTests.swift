import AgentViewKitTestSupport
import AppKit
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The side card of `/btw` shows the work of the fork with the rows of the
/// thread (``ItemRow``), and not as raw text.
///
/// The user: "the subagent view -- like when i get with /btw -- is really
/// 'raw' - like it is showing the runcode raw. this instead should use our
/// conversation view and render consistently".
///
/// The fork has a user message, a thought, a completed `runCode` call with
/// code in its raw input and a JSON output, and an answer. The test lays
/// the card out in a host with no window. No window shows.
@MainActor @Suite struct SideQuestionCardRowsTests {
  /// The question of the card.
  static let question = "What is the market doing?"

  /// The code of the `runCode` call.
  static let code = "const sideQuote = await tools.web.search({ query: \"sideCardRowsMarket\" });"

  /// The output of the `runCode` call.
  static let output = "{\"sideCardRowsResult\":{\"provider\":\"duckDuckGoHTML\"}}"

  /// The answer of the fork.
  static let answer = "The market is up today."

  /// The size of the host of the card.
  static let size = CGSize(width: 420, height: 600)

  /// A fork with a user message, a thought, a completed `runCode` call and
  /// an answer.
  static var fork: SessionModel {
    .preview(transcript: [
      .user(question),
      .thought("Side card rows thought: I search the web first."),
      .update(
        .toolCallUpdate(
          ToolCallUpdate(
            toolCallId: ToolCallId(rawValue: "side-card-rows-run"),
            content: .value([.content(Content(content: .text(TextContent(text: output))))]),
            name: .value("runCode"),
            rawInput: .value(.object(["code": .string(code)])),
            status: .value(.completed),
            title: .value("runCode")))),
      .agent(answer),
    ])
  }

  /// Lays out the card of a fork in a host with no window.
  ///
  /// - Parameter fork: The fork.
  /// - Returns: The host.
  static func host(_ fork: SessionModel) -> NSView {
    StyleViewHost.host(
      SideQuestionCard(question: question, session: fork, onOpen: {}, onClose: {}), size: size)
  }

  /// A production change that fails this test: the card shows only the
  /// agent messages of the fork, so the thought and the tool call do not
  /// show as the rows of the thread.
  @Test func theCardShowsTheThoughtTheToolCallAndTheAnswerAsThreadRows() throws {
    let fork = Self.fork
    let keys = fork.transcript.map(\.rowKey)
    BodyEvaluationCounter.reset(keys.map(ItemRow.counterKey(for:)))

    _ = Self.host(fork)

    let shown = fork.transcript.filter { BodyEvaluationCounter.count(ItemRow.counterKey(for: $0.rowKey)) > 0 }
    let kinds = shown.map(\.kind)
    #expect(kinds == [.thought, .toolCall, .agentMessage])
  }

  /// A production change that fails this test: the card shows the raw input
  /// or the raw output of a tool call as the text of a message.
  @Test func theCardShowsNoRawCodeOrOutputOfAToolCallAsText() throws {
    let host = Self.host(Self.fork)

    let texts = host.descendants.compactMap { ($0 as? NSTextView)?.string }
    #expect(!texts.isEmpty)
    #expect(!texts.contains { $0.contains(Self.code) || $0.contains(Self.output) })
  }
}
