import EditorSwiftUI
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// A copy of the data of one transcript row that sets its height and the
/// text of its chrome lines.
///
/// The copy is a value, so ``TranscriptRowHeights`` sends it to a background
/// task. Its hash is the content digest of the entry version. A row whose
/// look depends on data that the copy does not hold is not covered: its
/// kind is ``Kind/uncovered``, and no chrome rule gives its height. These rows
/// are not covered: a row with a view override, a message with a block that
/// is not text, an expanded thought, a tool call that waits, opens a child
/// session, runs in the background or shows location chips, a diff of more
/// than one file or with no patch text, an output with more rows than the
/// row limit, a terminal that still runs, a plan with unknown content and an
/// unknown entry.
nonisolated public struct TranscriptRowContent: Hashable, Sendable {
  /// The row key of the entry.
  public let rowKey: String

  /// The data of the row kind.
  let kind: Kind

  /// The time line of the entry (``EntryTimingView``), or `nil` when the
  /// entry has none: it has a start time or a shown duration. The time of an
  /// entry is written once, and the copy observes it.
  let timeLine: TimeLine?

  /// The two parts of the time of an entry that its time line shows.
  struct TimeLine: Hashable, Sendable {
    /// The start time, or `nil` when the entry has none.
    let startedAt: Date?

    /// The duration, in seconds, or `nil` when the entry has no end time.
    let duration: TimeInterval?
  }

  /// Whether the height of the row counts the time line below it. The cache
  /// sets it from the thread (``SwiftUI/View/transcriptTiming(_:)``) with
  /// ``showing(timeLine:)``, so it is part of the key of the kept heights: a
  /// switch of the times measures each row again one time.
  private(set) var showsTimeLine = false

  /// The data of each row kind.
  enum Kind: Hashable, Sendable {
    /// A user or an agent message: its sender, its text blocks, the send
    /// state of a user message, and whether the row shows the footer of the
    /// message actions (``MessageFooterKind/messageActions``).
    case message(role: MessageRole, blocks: [String], sendState: SendState?, hasActions: Bool)

    /// A collapsed thought: the title of its header.
    case collapsedThought(title: String)

    /// A tool call card.
    case toolCall(ToolCall)

    /// A terminal that ran a command.
    case terminal(Terminal)

    /// A plan: its rows.
    case plan([PlanRow])

    /// An error notice with its disclosure closed: the header line with the
    /// message alone (card ^twkd2yt). An open notice is measured.
    case collapsedError

    /// A compaction notice.
    case compaction(Compaction)

    /// A message from another session.
    case sessionMessage(participants: String, blocks: [String])

    /// An agent message with no text for the user, which draws no row
    /// (``TranscriptEntry/drawsNoRow``): its height is zero.
    case blank

    /// A row that no chrome rule covers.
    case uncovered
  }

  /// The data of a tool call card.
  struct ToolCall: Hashable, Sendable {
    /// The header of the card: its title, its kind and its status.
    let header: TranscriptToolCallHeader

    /// The symbol of the kind of the call.
    let kindSymbol: String

    /// The symbol of the status that the card shows.
    let statusSymbol: String

    /// The parts of the expanded body, or `nil` when the card is collapsed.
    let body: [BodyPart]?
  }

  /// One part of the expanded body of a tool call.
  enum BodyPart: Hashable, Sendable {
    /// A code block of JSON.
    case json(String)

    /// A text block.
    case text(String)

    /// A diff of one file.
    case diff(patch: String)

    /// The output of a command.
    case commandOutput(output: String)

    /// Whether the part is a section of the card of the call
    /// (`rowCardSection(fill:)`): a code block or the output of a command.
    var isSection: Bool {
      switch self {
      case .json, .commandOutput: true
      case .text, .diff: false
      }
    }
  }

  /// The data of one row of a plan.
  struct PlanRow: Hashable, Sendable {
    /// The text of the step.
    let text: String

    /// The symbol of the status of the step.
    let statusSymbol: String

    /// The symbol of the priority of the step.
    let prioritySymbol: String
  }

  /// The data of a terminal.
  struct Terminal: Hashable, Sendable {
    /// The command label.
    let command: String

    /// The working folder label, or `nil`.
    let folder: String?

    /// The shown output.
    let output: String

  }

  /// The data of a compaction notice.
  struct Compaction: Hashable, Sendable {
    /// The status summary.
    let summary: String

    /// The symbol name.
    let symbol: String

    /// The error text, or `nil`.
    let error: String?

    /// The text blocks of the summary.
    let blocks: [String]
  }

  /// Copies the data of `entry` that sets the height of its row.
  ///
  /// - Parameters:
  ///   - entry: The transcript entry.
  ///   - isExpanded: Whether the blocks of the row are expanded.
  ///   - footer: The kind of the footer of the message rows of the thread
  ///     (``MessageFooter``), or `nil` (the default) for no footer.
  ///   - toolCallOutputHidden: Whether a tool call row shows its header and
  ///     no body (``SwiftUI/View/toolCallOutputHidden(_:)``). The default is
  ///     `false`.
  @MainActor public init(
    entry: TranscriptEntry, isExpanded: Bool, footer: MessageFooterKind? = nil, toolCallOutputHidden: Bool = false
  ) {
    rowKey = entry.rowKey
    let timing = entry.timing
    timeLine =
      EntryTimingView.showsLine(startedAt: timing.startedAt, duration: timing.duration)
      ? TimeLine(startedAt: timing.startedAt, duration: timing.duration) : nil
    kind = Self.kind(
      of: entry, isExpanded: isExpanded, footer: footer, toolCallOutputHidden: toolCallOutputHidden)
  }

  /// The copy with the time line counted or not.
  ///
  /// - Parameter isShown: Whether the thread shows the time of each row.
  /// - Returns: The copy, whose height counts the time line when the entry
  ///   has one and the row draws.
  func showing(timeLine isShown: Bool) -> TranscriptRowContent {
    var copy = self
    copy.showsTimeLine = isShown && timeLine != nil
    return copy
  }

  /// The data of the row kind of `entry`.
  ///
  /// A message row with a custom footer is not covered: no rule knows the
  /// height of its footer (card ^grwk69d).
  ///
  /// - Parameters:
  ///   - entry: The transcript entry.
  ///   - isExpanded: Whether the blocks of the row are expanded.
  ///   - footer: The kind of the footer of the message rows, or `nil`.
  ///   - toolCallOutputHidden: Whether a tool call row shows no body.
  /// - Returns: The data.
  @MainActor private static func kind(
    of entry: TranscriptEntry, isExpanded: Bool, footer: MessageFooterKind?, toolCallOutputHidden: Bool
  ) -> Kind {
    switch entry {
    case .userMessage(let message):
      messageKind(role: .user, content: message.content, sendState: message.sendState, footer: footer)
    case .agentMessage(let message):
      isBlank(message.content)
        ? .blank : messageKind(role: .assistant, content: message.content, sendState: nil, footer: footer)
    case .thought:
      isExpanded ? .uncovered : .collapsedThought(title: ReasoningView.completedTitle(duration: entry.timing.duration))
    case .toolCall(let call):
      toolCall(call, isExpanded: isExpanded, outputHidden: toolCallOutputHidden).map(Kind.toolCall) ?? .uncovered
    case .terminal(let terminal):
      self.terminal(terminal).map(Kind.terminal) ?? .uncovered
    case .plan(let plan):
      plan.unknownContent == nil ? .plan(plan.entries.map(planRow)) : .uncovered
    case .error:
      isExpanded ? .uncovered : .collapsedError
    case .compaction(let compaction):
      self.compaction(compaction).map(Kind.compaction) ?? .uncovered
    case .sessionMessage(let message):
      sessionMessage(message)
    case .unknown:
      .uncovered
    }
  }

  /// The data of a user or an agent message.
  ///
  /// - Parameters:
  ///   - role: The sender of the message.
  ///   - content: The content blocks of the message.
  ///   - sendState: The send state of a user message, or `nil`.
  ///   - footer: The kind of the footer of the message rows, or `nil`.
  /// - Returns: The data, or ``Kind/uncovered`` for a block that is not
  ///   text or for a custom footer.
  private static func messageKind(
    role: MessageRole, content: [ContentBlock], sendState: SendState?, footer: MessageFooterKind?
  ) -> Kind {
    guard footer != .custom, let blocks = textBlocks(of: content) else { return .uncovered }
    return .message(role: role, blocks: blocks, sendState: sendState, hasActions: footer == .messageActions)
  }

  /// Whether a content list has nothing for the user to read: each block
  /// that the user sees is a text of white space only, or the list has no
  /// such block. An agent message with such content draws no row
  /// (``TranscriptEntry/drawsNoRow``).
  ///
  /// The check stops at the first character that is not white space, so a
  /// view that reads it on each chunk of a message does little work.
  ///
  /// - Parameter content: The content blocks.
  /// - Returns: `true` when the content has no text and no other block for
  ///   the user.
  static func isBlank(_ content: [ContentBlock]) -> Bool {
    content.allSatisfy { block in
      guard block.isVisibleToUser else { return true }
      guard case .text(let text) = block else { return false }
      return text.text.allSatisfy(\.isWhitespace)
    }
  }

  /// The texts of the shown blocks of a content list, with adjacent text
  /// joined as `EntryContentView` joins it.
  ///
  /// - Parameter content: The content blocks.
  /// - Returns: The texts, or `nil` when a shown block is not text.
  static func textBlocks(of content: [ContentBlock]) -> [String]? {
    let visible = EntryContentView.joiningAdjacentText(in: content).filter(\.isVisibleToUser)
    let texts = visible.compactMap { block -> String? in
      guard case .text(let text) = block else { return nil }
      return text.text
    }
    return texts.count == visible.count ? texts : nil
  }

  /// The data of a tool call card.
  ///
  /// - Parameters:
  ///   - call: The tool call.
  ///   - isExpanded: Whether the card is expanded.
  ///   - outputHidden: Whether the card hides its output. Such a card shows
  ///     no body and cannot expand.
  /// - Returns: The data, or `nil` when no rule covers the card.
  @MainActor private static func toolCall(_ call: ToolCallEntry, isExpanded: Bool, outputHidden: Bool) -> ToolCall? {
    let status = ToolCallBackground.shownStatus(of: call)
    guard call.linkedElicitationIDs.isEmpty, call.childSession == nil,
      !ToolCallBackground.showsBackgroundCaption(call, shownStatus: status)
    else { return nil }
    let kindSymbol = TranscriptRowSymbols.tool(call.shownKind)
    let statusSymbol = TranscriptRowSymbols.status(status)
    let header = TranscriptToolCallHeader(
      title: ToolCallView.displayTitle(call.shownTitle), kind: call.shownKind, status: status,
      disclosure: TranscriptToolCallHeader.Disclosure(isExpanded: isExpanded, outputHidden: outputHidden))
    guard header.disclosure.isExpanded else {
      return ToolCall(header: header, kindSymbol: kindSymbol, statusSymbol: statusSymbol, body: nil)
    }
    guard let body = toolCallBody(call) else { return nil }
    return ToolCall(header: header, kindSymbol: kindSymbol, statusSymbol: statusSymbol, body: body)
  }

  /// The parts of the expanded body of a tool call.
  ///
  /// - Parameter call: The tool call.
  /// - Returns: The parts, or `nil` when no rule covers a part.
  @MainActor private static func toolCallBody(_ call: ToolCallEntry) -> [BodyPart]? {
    let parts = call.parts
    guard ToolCallBody.chipLocations(call.locations, notShownBy: parts, id: call.id.rowKey).isEmpty else {
      return nil
    }
    let showsCommandOutput = call.shownKind == .execute && !parts.contains(where: \.isTerminal)
    let shown = parts.compactMap { bodyPart($0, showsCommandOutput: showsCommandOutput) }
    guard shown.count == parts.count else { return nil }
    let input = call.rawInput.map { BodyPart.json($0.prettyPrinted) }
    let output = call.rawOutput.map { BodyPart.json($0.prettyPrinted) }
    return [input].compactMap(\.self) + shown + [output].compactMap(\.self)
  }

  /// The data of one part of a tool call body.
  ///
  /// - Parameters:
  ///   - part: The part.
  ///   - showsCommandOutput: Whether a text part shows as command output.
  /// - Returns: The data, or `nil` when no rule covers the part.
  @MainActor private static func bodyPart(_ part: ToolCallPart, showsCommandOutput: Bool) -> BodyPart? {
    switch part {
    case .block(let block):
      guard block.isVisibleToUser, case .text(let text) = block else { return nil }
      guard showsCommandOutput else { return .text(text.text) }
      return commandOutput(text.text)
    case .diff(let diff):
      guard DiffSummary.files(of: diff).count == 1, let patch = DiffSummary.gitPatchText(of: diff) else {
        return nil
      }
      return .diff(patch: patch)
    case .terminal, .unknown:
      return nil
    }
  }

  /// The data of a command output.
  ///
  /// - Parameters:
  ///   - output: The output text.
  /// - Returns: The data, or `nil` when the output has more rows than the
  ///   row limit.
  @MainActor private static func commandOutput(_ output: String) -> BodyPart? {
    guard let shown = uncappedText(of: output, limit: CommandOutputView.defaultRowLimit) else { return nil }
    return .commandOutput(output: shown)
  }

  /// The shown text of an output, as the output views show it with the
  /// terminal palette of the theme.
  ///
  /// - Parameters:
  ///   - output: The output text.
  ///   - limit: The row limit of the view that shows the output.
  /// - Returns: The shown text, or `nil` when the output has more rows than
  ///   `limit`.
  @MainActor private static func uncappedText(of output: String, limit: Int) -> String? {
    let shown = TerminalOutput(output: output, palette: EnvironmentValues().editorTheme.terminalPalette, limit: limit)
    return shown.rows.isCapped ? nil : shown.rows.text
  }

  /// The data of a terminal.
  ///
  /// - Parameter terminal: The terminal.
  /// - Returns: The data, or `nil` when the terminal still runs or its
  ///   output has more rows than the row limit.
  @MainActor private static func terminal(_ terminal: TerminalEntry) -> Terminal? {
    guard terminal.exitStatus != nil,
      let shown = uncappedText(of: terminal.text, limit: TerminalView.defaultRowLimit)
    else { return nil }
    return Terminal(
      command: terminal.command ?? TerminalView.untitledCommand, folder: terminal.cwd?.rawValue,
      output: shown)
  }

  /// The data of one row of a plan.
  ///
  /// - Parameter entry: The plan entry.
  /// - Returns: The data.
  @MainActor private static func planRow(_ entry: PlanEntry) -> PlanRow {
    PlanRow(
      text: entry.content, statusSymbol: TranscriptRowSymbols.planStatus(entry.status),
      prioritySymbol: TaskListView.prioritySymbol(entry.priority))
  }

  /// The data of a compaction notice.
  ///
  /// - Parameter compaction: The compaction entry.
  /// - Returns: The data, or `nil` when a summary block is not text.
  @MainActor private static func compaction(_ compaction: CompactionEntry) -> Compaction? {
    guard let blocks = textBlocks(of: compaction.summary) else { return nil }
    let status = EditorStatus(compaction.status)
    return Compaction(
      summary: status.summary, symbol: CompactionEntryView.symbolName, error: compaction.error, blocks: blocks)
  }

  /// The data of a message from another session.
  ///
  /// - Parameter message: The session message entry.
  /// - Returns: The data.
  @MainActor private static func sessionMessage(_ message: SessionMessageEntry) -> Kind {
    guard let blocks = textBlocks(of: message.content) else { return .uncovered }
    let participants = SessionMessageView.participantsText(
      sender: message.senderSessionId, recipient: message.recipientSessionId,
      message: SessionMessageView.sender(in: message.meta))
    return .sessionMessage(participants: participants, blocks: blocks)
  }
}

extension TranscriptEntry {
  /// Whether the entry draws no row in the thread: an agent message with
  /// no text for the user (``TranscriptRowContent/isBlank(_:)``), such as the
  /// message that only carries the usage of a turn with no text. The row of
  /// such an entry has no bubble, no header and no footer, and its height is
  /// zero, so the thread puts no spacing around it
  /// (``TranscriptRowGeometry``).
  var drawsNoRow: Bool {
    guard case .agentMessage(let message) = self else { return false }
    return TranscriptRowContent.isBlank(message.content)
  }
}
