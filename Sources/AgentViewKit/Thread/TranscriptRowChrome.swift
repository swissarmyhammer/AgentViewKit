import CoreGraphics
import FoundationModelsACPClient

/// The chrome rule of each row kind: the padding, the header heights and the
/// block frames that AgentViewKit adds around the text parts of a row.
///
/// Each rule is a pure function of the row content and the theme metrics.
/// A rule gives the layout tree of its row (``TranscriptRowNode``), and the
/// height of the row is the height of that tree with the text measure. A
/// rule follows the layout of the views of its row kind, so a change to that
/// layout changes the rule too. The tests of the rules mount each row kind
/// and compare its height with the rule.
nonisolated public enum TranscriptRowChrome {
  /// The height of a text part at a width.
  public typealias Measure = (TranscriptTextPart, CGFloat) -> CGFloat

  /// The language of the code blocks of the raw input and output of a call.
  static let jsonLanguage = "json"

  /// The height of a row.
  ///
  /// - Parameters:
  ///   - content: The content of the row.
  ///   - width: The width of the row.
  ///   - metrics: The theme metrics.
  ///   - measure: The height of a text part at a width. A rule calls it for
  ///     each text part in the order of the parts from top to bottom.
  /// - Returns: The height, or `nil` when no rule covers the content.
  public static func height(
    of content: TranscriptRowContent, width: CGFloat, metrics: TranscriptRowMetrics, measure: Measure
  ) -> CGFloat? {
    withoutActuallyEscaping(measure) { measure in
      layout(of: content, metrics: metrics)?.height(width: width, measure: measure)
    }
  }

  /// The layout tree of a row, with the time line below it when the row
  /// shows one.
  ///
  /// The time line is a node of the tree, one chrome line below the row with
  /// the space of the stack of the row and the line
  /// (``EntryTimingDecorator``). Thus the height of the row and the flat form
  /// of the row (``TranscriptFlatRowPlan``) count it the same way. A row that
  /// draws no row (``TranscriptRowContent/Kind/blank``) has no line.
  ///
  /// - Parameters:
  ///   - content: The content of the row.
  ///   - metrics: The theme metrics.
  /// - Returns: The tree, or `nil` when no rule covers the content.
  static func layout(of content: TranscriptRowContent, metrics: TranscriptRowMetrics) -> TranscriptRowNode? {
    guard let row = TranscriptRowRule(metrics: metrics).layout(of: content.kind) else { return nil }
    guard content.showsTimeLine, content.kind != .blank, let timeLine = content.timeLine,
      let height = metrics.height(.timeLine)
    else { return row }
    let line = TranscriptRowNode.chrome(
      height: height, line: .timeLine(startedAt: timeLine.startedAt, duration: timeLine.duration))
    return .stack([row, line], spacing: metrics.spacingXS)
  }
}

/// The chrome rules with their metrics.
nonisolated private struct TranscriptRowRule {
  /// The theme metrics.
  let metrics: TranscriptRowMetrics

  /// The layout tree of a row of one kind.
  ///
  /// - Parameter kind: The data of the row kind.
  /// - Returns: The tree, or `nil` when no rule covers the row.
  func layout(of kind: TranscriptRowContent.Kind) -> TranscriptRowNode? {
    switch kind {
    case .message(let role, let blocks, let sendState, let hasActions):
      message(role: role, blocks: blocks, sendState: sendState, hasActions: hasActions)
    case .collapsedThought(let title): collapsedThought(title: title)
    case .toolCall(let call): toolCall(call)
    case .terminal(let terminal): self.terminal(terminal)
    case .plan(let rows): plan(rows)
    case .collapsedError: collapsedError
    case .compaction(let compaction): self.compaction(compaction)
    case .sessionMessage(let participants, let blocks): sessionMessage(participants: participants, blocks: blocks)
    case .blank: .chrome(height: .zero, line: nil)
    case .uncovered: nil
    }
  }

  // MARK: - Shared chrome

  /// A row card around a list of parts (`rowCard(fill:)`).
  ///
  /// `ContentTileStack` puts the tile gap between the parts, and the card
  /// pads the stack on each side and has its edge.
  ///
  /// - Parameter parts: The parts, or `nil` for a part that no rule covers.
  /// - Returns: The card, or `nil` when a part has no rule.
  func card(_ parts: [TranscriptRowNode?]) -> TranscriptRowNode? {
    stack(parts, spacing: metrics.tileGap).map { .card($0, padding: metrics.tilePadding) }
  }

  /// A row card around a stack of parts (``card(_:)``).
  ///
  /// - Parameter parts: The parts, or `nil` for a part that no rule covers.
  /// - Returns: The card, or `nil` when a part has no rule.
  func card(_ parts: TranscriptRowNode?...) -> TranscriptRowNode? {
    card(parts)
  }

  /// A section of a row card around a header line and a text
  /// (`rowCardSection(fill:)`).
  ///
  /// - Parameters:
  ///   - header: The header line, or `nil` for a line that no rule covers.
  ///   - body: The text below the header line.
  ///   - end: What stands below the section.
  /// - Returns: The section, or `nil` when the header has no rule.
  func section(
    header: TranscriptRowNode?, body: TranscriptRowNode, end: TranscriptRowNode.SectionEnd
  ) -> TranscriptRowNode? {
    stack([header, body], spacing: metrics.tileGap).map { .section($0, inset: metrics.tilePadding, end: end) }
  }

  /// The views of a stack in a row card, some of which are sections of the
  /// card, as `ToolCallBody` and `ResponseView` stack them: the tile gap
  /// stands between two views, and two sections that are adjacent have no
  /// gap.
  ///
  /// - Parameters:
  ///   - isSection: Whether each view is a section of the card.
  ///   - isTail: Whether the bottom of the stack is the bottom of the
  ///     content of the card.
  ///   - view: Makes the view at an index. It gets what stands below the
  ///     view when the view is a section.
  /// - Returns: The stack, or `nil` when a view has no rule.
  func sectionStack(
    isSection: [Bool], isTail: Bool, view: (Int, TranscriptRowNode.SectionEnd) -> TranscriptRowNode?
  ) -> TranscriptRowNode? {
    var nodes: [TranscriptRowNode?] = []
    for index in isSection.indices {
      let joinsPrevious = index > 0 && isSection[index] && isSection[index - 1]
      let joinsNext = index + 1 < isSection.count && isSection[index] && isSection[index + 1]
      let isLast = index == isSection.count - 1
      if index > 0 && !joinsPrevious {
        nodes.append(.space(metrics.tileGap))
      }
      nodes.append(view(index, joinsNext ? .joined : (isTail && isLast ? .tail : .rule)))
    }
    return stack(nodes, spacing: .zero)
  }

  /// All parts.
  ///
  /// - Parameter parts: The parts, or `nil` for a part that no rule covers.
  /// - Returns: The parts, or `nil` when a part has no rule.
  func all(_ parts: [TranscriptRowNode?]) -> [TranscriptRowNode]? {
    let nodes = parts.compactMap(\.self)
    return nodes.count == parts.count ? nodes : nil
  }

  /// A stack of parts with a spacing between them.
  ///
  /// - Parameters:
  ///   - parts: The parts, or `nil` for a part that no rule covers.
  ///   - spacing: The spacing.
  /// - Returns: The stack, or `nil` when a part has no rule.
  func stack(_ parts: [TranscriptRowNode?], spacing: CGFloat) -> TranscriptRowNode? {
    all(parts).map { .stack($0, spacing: spacing) }
  }

  /// A line of views that a horizontal stack centers.
  ///
  /// - Parameter parts: The views.
  /// - Returns: The line, or `nil` when a view has no rule.
  func line(_ parts: TranscriptRowNode?...) -> TranscriptRowNode? {
    all(parts).map(TranscriptRowNode.line)
  }

  /// A line of chrome views of fixed heights, which the flat form draws as
  /// one chrome line.
  ///
  /// - Parameters:
  ///   - heights: The heights of the views, or `nil` for a view that the
  ///     probe did not lay out.
  ///   - line: The chrome line of the views, or `nil` for a line that the
  ///     flat form does not draw.
  /// - Returns: The chrome view of the height of the tallest view, or `nil`
  ///   when a view has no height.
  func chrome(_ heights: CGFloat?..., line: TranscriptChromeLine?) -> TranscriptRowNode? {
    chrome(heights, line: line)
  }

  /// A chrome line of the heights of a list of chrome views
  /// (``chrome(_:line:)``).
  ///
  /// - Parameters:
  ///   - heights: The heights of the chrome views, or `nil` for a view that
  ///     the probe did not lay out.
  ///   - line: The chrome line that the flat form draws, or `nil`.
  /// - Returns: The line, or `nil` when a height is not known.
  func chrome(_ heights: [CGFloat?], line: TranscriptChromeLine?) -> TranscriptRowNode? {
    let known = heights.compactMap(\.self)
    guard known.count == heights.count else { return nil }
    return .chrome(height: known.max() ?? .zero, line: line)
  }

  /// A text part.
  ///
  /// - Parameters:
  ///   - text: The text.
  ///   - style: The kind of view that shows the text.
  /// - Returns: The text part.
  func text(_ text: String, _ style: TranscriptTextPart.Style) -> TranscriptRowNode {
    .text(TranscriptTextPart(text: text, style: style))
  }

  /// A `ResponseView` in a row card: one rendered Markdown view, or a stack
  /// of prose and code blocks when the text has a code fence. Each code
  /// block is a section of the card.
  ///
  /// - Parameters:
  ///   - markdown: The Markdown text.
  ///   - isTail: Whether the bottom of the response is the bottom of the
  ///     content of the card (`EnvironmentValues.rowCardTail`).
  /// - Returns: The response.
  func response(_ markdown: String, isTail: Bool) -> TranscriptRowNode? {
    let pieces = MarkdownCodeFences.segments(in: markdown)
    guard pieces.contains(where: \.isCode) else { return text(markdown, .markdown) }
    return sectionStack(isSection: pieces.map(\.isCode), isTail: isTail) { index, end in
      switch pieces[index] {
      case .prose(let prose): text(prose, .markdown)
      case .code(let code, let language, let filename):
        codeBlock(
          code, language: language, filename: filename,
          title: CodeBlockView.title(language: language, filename: filename), end: end)
      }
    }
  }

  /// The responses of the blocks of an entry (`EntryContentView`). Only the
  /// last block can be the end of the card.
  ///
  /// - Parameters:
  ///   - blocks: The text blocks.
  ///   - isTail: Whether the bottom of the blocks is the bottom of the
  ///     content of the card.
  /// - Returns: The response of each block.
  func responses(_ blocks: [String], isTail: Bool) -> [TranscriptRowNode?] {
    blocks.enumerated().map { index, block in response(block, isTail: isTail && index == blocks.count - 1) }
  }

  /// A `CodeBlockView` in a row card: a section of the card with the header
  /// of a code block (`CodeBlockHeader`) and the code.
  ///
  /// - Parameters:
  ///   - code: The code.
  ///   - language: The language of the code, or `nil`.
  ///   - filename: The file name of the code, or `nil`. It gives the icon
  ///     of the header.
  ///   - title: The title of the header, or `nil` for a header that the
  ///     flat form does not draw.
  ///   - end: What stands below the section.
  /// - Returns: The code block.
  func codeBlock(
    _ code: String, language: String?, filename: String? = nil, title: String?, end: TranscriptRowNode.SectionEnd
  ) -> TranscriptRowNode? {
    let iconName = CodeBlockView.iconName(language: language, filename: filename)
    let header = chrome(
      metrics.height(.rowHeader),
      line: title.map { TranscriptChromeLine.codeBlockHeader(title: $0, iconName: iconName) })
    // The part names the language as the view of the block keeps it, so
    // the slot of the view finds the picture of the part.
    let style = TranscriptTextPart.Style.code(language: CodeBlockView.normalized(language))
    return section(header: header, body: text(code, style), end: end)
  }

  /// A header line with a title of one line (`RowHeader`), which the flat
  /// form does not draw.
  var rowHeader: TranscriptRowNode? {
    chrome(metrics.height(.rowHeader), line: nil)
  }

  // MARK: - Row kinds

  /// The rule of a user or an agent message (`TranscriptMessageView`): a
  /// row card around the header line, the blocks and the row of the message
  /// actions of a footer of ``MessageActions``, in a stack with the small
  /// spacing (`MessageLayout`). The send state symbol of a user message
  /// stands in the status column of the header line. Each code block of the
  /// blocks is a section of the card.
  ///
  /// - Parameters:
  ///   - role: The sender of the message.
  ///   - blocks: The text blocks.
  ///   - sendState: The send state of a user message, or `nil`.
  ///   - hasActions: Whether the footer shows the message actions.
  /// - Returns: The message.
  func message(role: MessageRole, blocks: [String], sendState: SendState?, hasActions: Bool) -> TranscriptRowNode? {
    let header = chrome(metrics.height(.messageHeader), line: .messageHeader(role, sendState))
    let actions = hasActions ? [chrome(metrics.height(.messageActions), line: .messageActions(nil))] : []
    // With no footer, the blocks are the end of the card.
    let parts = [header] + responses(blocks, isTail: !hasActions) + actions
    return stack(parts, spacing: metrics.spacingS).map { .card($0, padding: metrics.tilePadding) }
  }

  /// The rule of a collapsed thought (`ReasoningBlock`): a row card with
  /// the header line.
  ///
  /// - Parameter title: The title of the header.
  /// - Returns: The thought.
  func collapsedThought(title: String) -> TranscriptRowNode? {
    card(chrome(metrics.height(.rowHeader), line: .thoughtHeader(title: title)))
  }

  /// The rule of a tool call card (`ToolCallView`): a row card with the
  /// header line, and the body parts when the card is expanded. The header
  /// of a card that can expand is a button.
  ///
  /// - Parameter call: The data of the card.
  /// - Returns: The card.
  func toolCall(_ call: TranscriptRowContent.ToolCall) -> TranscriptRowNode? {
    let height = metrics.height(call.header.disclosure == .hidden ? .rowHeader : .buttonRowHeader)
    let header = chrome(height, line: .toolCallHeader(call.header))
    // An expanded card with no body part has the height of its header
    // (`ToolCallBody.hasContent(entry:registration:)`).
    guard let body = call.body, !body.isEmpty else { return card(header) }
    return card(header, toolCallBody(body))
  }

  /// The body of a tool call (`ToolCallBody`): the parts, with the tile gap
  /// between two parts and no gap between two sections of the card. The
  /// body is the end of the card.
  ///
  /// - Parameter parts: The parts.
  /// - Returns: The body.
  func toolCallBody(_ parts: [TranscriptRowContent.BodyPart]) -> TranscriptRowNode? {
    sectionStack(isSection: parts.map(\.isSection), isTail: true) { index, end in
      switch parts[index] {
      case .json(let json): codeBlock(json, language: TranscriptRowChrome.jsonLanguage, title: nil, end: end)
      case .text(let markdown): response(markdown, isTail: end == .tail)
      case .diff(let patch): diff(patch)
      case .commandOutput(let output): section(header: rowHeader, body: text(output, .output), end: end)
      }
    }
  }

  /// The rule of a diff in a tool call (`DiffView`): the file chip, then the
  /// diff, with the tile gap and no padding.
  ///
  /// - Parameter patch: The git patch text.
  /// - Returns: The diff.
  func diff(_ patch: String) -> TranscriptRowNode? {
    stack([chrome(metrics.height(.pathChip), line: nil), text(patch, .diff)], spacing: metrics.tileGap)
  }

  /// The rule of a terminal (`TerminalView`): a row card with the header
  /// line and the output.
  ///
  /// - Parameter terminal: The data of the terminal.
  /// - Returns: The terminal.
  func terminal(_ terminal: TranscriptRowContent.Terminal) -> TranscriptRowNode? {
    card(rowHeader, text(terminal.output, .output))
  }

  /// The rule of a plan (`TaskListView`): a row card with the header line,
  /// then the steps.
  ///
  /// - Parameter rows: The steps of the plan.
  /// - Returns: The plan.
  func plan(_ rows: [TranscriptRowContent.PlanRow]) -> TranscriptRowNode? {
    card([rowHeader] + rows.map(planRow))
  }

  /// The rule of one step of a plan (`PlanEntryRow`): a header line whose
  /// title is a label that can wrap. The three symbol columns of the line
  /// add no height.
  ///
  /// - Parameter row: The data of the step.
  /// - Returns: The step.
  func planRow(_ row: TranscriptRowContent.PlanRow) -> TranscriptRowNode? {
    let columns = metrics.symbolColumnWidth * CGFloat(TranscriptRowRule.rowHeaderColumnCount)
    let gaps = metrics.spacingS * CGFloat(TranscriptRowRule.rowHeaderGapCount)
    return .narrowed(text(row.text, .label(.ui(.body))), by: columns + gaps)
  }

  /// The number of symbol columns of a header line (`RowHeader`): the
  /// symbol, the action and the status.
  static let rowHeaderColumnCount = 3

  /// The number of small gaps of a header line with no detail
  /// (`RowHeader`): the stack spaces after the symbol, after the title,
  /// after the flexible space, and after the action.
  static let rowHeaderGapCount = 4

  /// The rule of a compaction notice (`CompactionEntryView`): a row card
  /// with the header line, the error label and the summary blocks.
  ///
  /// - Parameter compaction: The data of the notice.
  /// - Returns: The notice.
  func compaction(_ compaction: TranscriptRowContent.Compaction) -> TranscriptRowNode? {
    let error = compaction.error.map { text($0, .label(.ui(.callout))) }
    return card([rowHeader] + [error].compactMap(\.self) + responses(compaction.blocks, isTail: true))
  }

  /// The rule of an error notice whose disclosure is closed (`ErrorView`):
  /// a row card with the header line, whose title is the message.
  var collapsedError: TranscriptRowNode? {
    card(rowHeader)
  }

  /// The rule of a message from another session (`SessionMessageView`): a
  /// row card with the header line of the participants, then the blocks.
  ///
  /// - Parameters:
  ///   - participants: The participants text.
  ///   - blocks: The text blocks.
  /// - Returns: The message.
  func sessionMessage(participants: String, blocks: [String]) -> TranscriptRowNode? {
    card([rowHeader] + responses(blocks, isTail: true))
  }
}
