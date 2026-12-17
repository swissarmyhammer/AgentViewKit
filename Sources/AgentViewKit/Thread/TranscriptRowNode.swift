import CoreGraphics
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient

/// The layout of one row as the chrome rules give it: the text parts and the
/// chrome views of the row, and how the views of the row stack them (card
/// ^9ync5h3).
///
/// ``TranscriptRowChrome`` gives the tree of a row kind. The height of the
/// row is the height of the tree (``height(width:measure:)``), so the height
/// cache and the flat form of a static row (``TranscriptFlatRowPlan``) read
/// the same rule: the flat form places each part at the place of the tree,
/// and its height is the height of the cache.
nonisolated indirect enum TranscriptRowNode: Hashable, Sendable {
  /// A text part in the whole width of its place.
  case text(TranscriptTextPart)

  /// A chrome view of a fixed height, such as a header line. `line` names
  /// the chrome line that the flat form draws in its place, or is `nil` for
  /// a view that the flat form does not draw.
  case chrome(height: CGFloat, line: TranscriptChromeLine?)

  /// Views one below the other, with a spacing between them.
  case stack([TranscriptRowNode], spacing: CGFloat)

  /// Views side by side in one line: the height of the tallest view.
  case line([TranscriptRowNode])

  /// A view with a padding on each edge.
  case inset(TranscriptRowNode, padding: CGFloat)

  /// A view with less width than its place, such as a label after a
  /// symbol column.
  case narrowed(TranscriptRowNode, by: CGFloat)

  /// An empty space of a fixed height between two views of a stack.
  case space(CGFloat)

  /// A row card around a view (`rowCard(fill:)`): a padding on each edge,
  /// and the edge of the card.
  case card(TranscriptRowNode, padding: CGFloat)

  /// A section of a row card around a view (`rowCardSection(fill:)`), such
  /// as a code block in a message. The section goes out of the inset of its
  /// card at the leading and the trailing edge, and it has that inset as its
  /// own padding, so its view has the width of its place. `inset` is the
  /// padding above the view, and below it when the section is not the end
  /// of its card. A rule stands above the section, and below it when `end`
  /// is ``SectionEnd/rule``.
  case section(TranscriptRowNode, inset: CGFloat, end: SectionEnd)

  /// What stands below a section of a row card.
  enum SectionEnd: Hashable, Sendable {
    /// Other content of the card: the section has its padding and a rule
    /// below it.
    case rule

    /// A section: the section has its padding and no rule below it. The
    /// rule above the next section divides the two.
    case joined

    /// The end of the card: the section has no padding and no rule below
    /// it. The padding of the card is below it.
    case tail

    /// The padding below a section with an inset.
    ///
    /// - Parameter inset: The inset of the card.
    /// - Returns: The padding.
    func padding(inset: CGFloat) -> CGFloat {
      self == .tail ? .zero : inset
    }
  }

  /// The number of edges that a padding pads on one axis: SwiftUI
  /// `padding(_:)` pads the leading and the trailing edge, or the top and the
  /// bottom edge.
  static let paddedEdgesPerAxis: CGFloat = 2

  /// The height of the tree at a width.
  ///
  /// The tree calls `measure` for each text part in the order of the parts
  /// from top to bottom.
  ///
  /// - Parameters:
  ///   - width: The width of the place of the tree.
  ///   - measure: The height of a text part at a width.
  /// - Returns: The height.
  func height(width: CGFloat, measure: TranscriptRowChrome.Measure) -> CGFloat {
    switch self {
    case .text(let part): measure(part, width)
    case .chrome(let height, _): height
    case .stack(let nodes, let spacing):
      nodes.map { $0.height(width: width, measure: measure) }.reduce(.zero, +)
        + spacing * CGFloat(max(nodes.count - 1, .zero))
    case .line(let nodes): nodes.map { $0.height(width: width, measure: measure) }.max() ?? .zero
    case .inset(let node, let padding):
      node.height(width: width - padding * Self.paddedEdgesPerAxis, measure: measure)
        + padding * Self.paddedEdgesPerAxis
    case .narrowed(let node, let amount): node.height(width: width - amount, measure: measure)
    case .space(let height): height
    case .card(let node, let padding):
      node.height(width: width - padding * Self.paddedEdgesPerAxis, measure: measure)
        + padding * Self.paddedEdgesPerAxis
    case .section(let node, let inset, let end):
      inset + node.height(width: width, measure: measure) + end.padding(inset: inset)
    }
  }
}

/// One chrome line of a row that the flat form of a static row draws: a
/// picture of the real view of the line (``TranscriptChromeLineView``, card
/// ^9ync5h3).
///
/// Each case holds the data that the view of the line reads, so two lines
/// with the same value look the same.
nonisolated enum TranscriptChromeLine: Hashable, Sendable {
  /// The header line of a message (``MessageHeaderLine``): the symbol and
  /// the name of the sender, and the send state symbol of a user message in
  /// the status column (``SendStateSymbol``), or `nil` for no send state.
  case messageHeader(MessageRole, SendState?)

  /// The row of the message actions in the footer of a message
  /// (``MessageActions``, card ^grwk69d), with its look. The chrome rule
  /// does not know the look: the buttons and their states come from the
  /// environment of the row, so the tree holds `nil`, and the flat row
  /// draws the line with the look of its row
  /// (``TranscriptMessageActionsLine``).
  case messageActions(MessageActionsLook?)

  /// The header of a code block: its symbol, its title and its copy button
  /// (`CodeBlockHeader`). `iconName` names the bundled icon of the language
  /// (``CodeBlockView/iconName(language:filename:)``), or is `nil` for the
  /// code symbol.
  case codeBlockHeader(title: String, iconName: String?)

  /// The header of a closed thought: its title and its disclosure button
  /// (`ReasoningHeader`).
  case thoughtHeader(title: String)

  /// The header of a tool call card (`ToolCallHeaderLabel`).
  case toolCallHeader(TranscriptToolCallHeader)

  /// The time line below a row (``EntryTimingLine``): the start time and the
  /// duration of the entry. The time of an entry is written one time, so the
  /// line holds still. The flat form shows the line itself, and not a
  /// picture of it, because no other row has the same two times.
  case timeLine(startedAt: Date?, duration: TimeInterval?)
}

/// The data of the header of a tool call card that the flat form of its row
/// draws (card ^9ync5h3).
nonisolated struct TranscriptToolCallHeader: Hashable, Sendable {
  /// The shown title of the call.
  let title: String

  /// The shown kind of the call.
  let kind: ToolKind

  /// The shown status of the call.
  let status: ToolCallStatus

  /// The disclosure state of the card.
  let disclosure: Disclosure

  /// The disclosure state of a tool call card.
  enum Disclosure: Hashable, Sendable {
    /// The card hides its output (``SwiftUI/View/toolCallOutputHidden(_:)``)
    /// and cannot expand: its header is not a button, and it shows no
    /// disclosure symbol.
    case hidden

    /// The card can expand, and it is collapsed.
    case collapsed

    /// The card is expanded.
    case expanded

    /// The disclosure state of a card. This is the one rule that a card
    /// with hidden output is never expanded: the row and the height cache
    /// both read it.
    ///
    /// - Parameters:
    ///   - isExpanded: Whether the store expands the card.
    ///   - outputHidden: Whether the card hides its output.
    init(isExpanded: Bool, outputHidden: Bool) {
      guard !outputHidden else {
        self = .hidden
        return
      }
      self = isExpanded ? .expanded : .collapsed
    }

    /// Whether the card is expanded.
    var isExpanded: Bool {
      self == .expanded
    }
  }
}
