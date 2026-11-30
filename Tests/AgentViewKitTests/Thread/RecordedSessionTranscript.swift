import FoundationModelsACP
import FoundationModelsACPClient

@testable import AgentViewKit

/// The entries of a real recorded session, in a small copy (card ^3gqqhkw).
///
/// The real-host bench of card ^tkd007j flicked the session "Monday Stocks"
/// (13 entries) in a bare ``ConversationView``. This copy has the same
/// entries in the same order, with the same kinds of content blocks:
///
/// - a user message of one text block,
/// - five pairs of a thought and a completed tool call: the thought is many
///   text chunks, and the tool call comes only as a tool call update with a
///   name, a title, a raw input object, one text block of JSON output, and
///   no kind,
/// - a last thought with Markdown lists,
/// - the agent answer: Markdown with bold text, bullet lists and a numbered
///   list.
///
/// The texts are shorter than in the session. Each text and each id holds
/// the name of the test, so the rows of one test are not the rows of
/// another test: EditorKit keeps the work of a text that it laid out
/// before.
enum RecordedSessionTranscript {
  /// The number of entries of the session.
  static let entryCount = 13

  /// The number of thought and tool call pairs before the answer.
  static let toolTurns = 5

  /// The number of the text chunks of each thought.
  static let thoughtChunks = 12

  /// The number of the result rows of the JSON output of each tool call.
  static let resultRows = 8

  /// The items of the session.
  ///
  /// - Parameter name: The name of the test, which each text and each id
  ///   holds.
  /// - Returns: The user message, the thought and tool call pairs, the last
  ///   thought and the answer.
  static func items(in name: String) -> [PreviewTranscriptItem] {
    var items: [PreviewTranscriptItem] = [
      .update(.userMessageChunk(chunk(userText(in: name), id: MessageId(rawValue: "\(name)-user"))))
    ]
    for turn in 0..<toolTurns {
      items += thought(turn, in: name)
      items.append(toolCall(turn, in: name))
    }
    items += thought(toolTurns, in: name)
    items.append(.update(.agentMessageChunk(chunk(answerText(in: name), id: MessageId(rawValue: "\(name)-answer")))))
    return items
  }

  /// A content chunk of one text block.
  ///
  /// - Parameters:
  ///   - text: The text of the block.
  ///   - id: The message id.
  /// - Returns: The chunk.
  static func chunk(_ text: String, id: MessageId) -> ContentChunk {
    ContentChunk(content: .text(TextContent(text: text)), messageId: id)
  }

  /// The user message.
  ///
  /// - Parameter name: The name of the test.
  /// - Returns: The text.
  static func userText(in name: String) -> String {
    "what is expected for the us stock market today (\(name))"
  }

  /// The chunks of one thought, as the agent streams them.
  ///
  /// - Parameters:
  ///   - turn: The number of the thought.
  ///   - name: The name of the test.
  /// - Returns: The chunks of the thought, with one message id.
  static func thought(_ turn: Int, in name: String) -> [PreviewTranscriptItem] {
    let id = MessageId(rawValue: "\(name)-thought-\(turn)")
    return (0..<thoughtChunks).map { index in
      let text =
        index == thoughtChunks - 1
        ? "\n\n**Futures (\(name)):**\n- S&P 500 futures: 7,334, +0.35%\n- Nasdaq 100 futures: 26,986, +0.82%\n"
        : "The user asks about the market of \(name) today, so I search for tools (part \(index) of \(turn)). "
      return .update(.agentThoughtChunk(chunk(text, id: id)))
    }
  }

  /// One completed tool call, as the agent replays it: a tool call update
  /// with no earlier tool call, and with no kind.
  ///
  /// - Parameters:
  ///   - turn: The number of the call.
  ///   - name: The name of the test.
  /// - Returns: The item.
  static func toolCall(_ turn: Int, in name: String) -> PreviewTranscriptItem {
    let tool = turn == 0 ? "searchTools" : "runCode"
    let input: JSONValue =
      turn == 0
      ? .object(["task": .string("Fetch current US stock market data for \(name)")])
      : .object(["code": .string("const q\(turn) = await tools.web.search({ query: \"\(name)\" });\nreturn q\(turn);")])
    return .update(
      .toolCallUpdate(
        ToolCallUpdate(
          toolCallId: ToolCallId(rawValue: "\(name)-call-\(turn)"),
          content: .value([.content(Content(content: .text(TextContent(text: output(turn, in: name)))))]),
          name: .value(tool),
          rawInput: .value(input),
          status: .value(.completed),
          title: .value(tool))))
  }

  /// The JSON output of one tool call: one long line of ranked results.
  ///
  /// - Parameters:
  ///   - turn: The number of the call.
  ///   - name: The name of the test.
  /// - Returns: The text.
  static func output(_ turn: Int, in name: String) -> String {
    let results = (1...resultRows).map { rank in
      "{\"rank\":\(rank),\"snippet\":\"Premarket briefing \(rank) of \(name) for call \(turn).\","
        + "\"title\":\"Stock Market Today \(rank)\",\"url\":\"https:\\/\\/example.com\\/\(rank)\"}"
    }
    return "{\"q\(turn)\":{\"correction\":null,\"provider\":\"duckDuckGoHTML\",\"results\":["
      + results.joined(separator: ",") + "]}}"
  }

  /// The agent answer: Markdown with bold text, bullet lists and a
  /// numbered list, as in the session.
  ///
  /// - Parameter name: The name of the test.
  /// - Returns: The Markdown text.
  static func answerText(in name: String) -> String {
    """
    **Expectation for today (\(name)): a higher open, led by chip stocks. All three major indices point up, \
    and the premarket call is risk-on with medium confidence.**

    **Futures (about 7:00 a.m. ET, delayed quotes)**
    - S&P 500: 7,334, +0.35%
    - Nasdaq 100: 26,986, +0.82%
    - Dow: 50,888, +0.13%
    - Russell 2000: 2,764, +0.34%

    **What drives the session**
    1. **Chip rally from Asia.** Kospi rose 6.2% (SK Hynix +11%, Samsung +7%), Taiex 4.6%, Nikkei 2.3%. \
    US chip names follow in premarket: Seagate +6.7%, Sandisk +6.1%, Western Digital +5.4%, Micron +3.6%.
    2. **SpaceX–Tesla merger report.** The Wall Street Journal reports talks on an all-stock deal. \
    No deal is announced. Tesla is a large Nasdaq 100 weight, so it can move the index.
    3. **Oil up on Houthi attacks.** WTI is about $83.4, up. Higher oil adds to inflation worries.

    **Today's schedule (ET)**
    - 9:30 a.m. open, 4:00 p.m. close
    - 9:45 a.m. Chicago PMI — a hot print could push the 10-year yield (now 4.94%) toward 5%
    - After the close: Rubrik (RBRK) earnings, options imply ±13.7%

    **Main risks**
    - Chip stocks give back their gains by midday and pull the Nasdaq 100 below Friday's close.
    - The 10-year yield moves toward 5% on the Chicago PMI.
    """
  }
}
