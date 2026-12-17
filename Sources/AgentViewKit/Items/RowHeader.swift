import EditorStyle
import EditorSwiftUI
import EditorTheme
import SwiftUI

/// The header line of each row of a conversation, and of each section of a
/// row: one layout with five slots (the user, 2026-12-06).
///
/// The slots stand in this order, with the small spacing between them:
///
/// 1. The symbol, in the symbol column of the style.
/// 2. The title. It starts at one x in each row.
/// 3. A flexible space.
/// 4. The detail, such as a folder or the number of a failed exit.
/// 5. The action, in a symbol column: the chevron of a row that expands, or
///    a tool button such as Copy.
/// 6. The status, in the last symbol column, at the trailing edge.
///
/// An empty symbol, action or status slot keeps its column. Thus the status
/// of each row stands in one column, and the action of each row stands in
/// the column before it. Nothing but a status stands in the status column.
/// No row makes its own header line.
///
/// The three symbol columns add no height to the line: the height of the
/// line is the height of the title. Thus each header line with a title of
/// one line has one height.
///
/// The header sets one font for its slots: the UI font of the theme at the
/// caption style of the button tokens (`EditorStyle.buttons.captionStyle`),
/// the font of an EditorKit plain button. Thus the title and the symbols of
/// each row have one size, in a button and out of one.
struct RowHeader<Symbol: View, Title: View, Detail: View, Action: View, Status: View>: View {
  /// The symbol at the leading edge.
  let symbol: Symbol

  /// The title.
  let title: Title

  /// The detail before the action column.
  let detail: Detail

  /// The action in the column before the status column.
  let action: Action

  /// The status in the last column.
  let status: Status

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.chromeFont) private var chromeFont

  /// Makes a header line.
  ///
  /// - Parameters:
  ///   - symbol: The symbol at the leading edge.
  ///   - title: The title.
  ///   - detail: The detail before the action column.
  ///   - action: The action in the column before the status column.
  ///   - status: The status in the last column.
  init(
    @ViewBuilder symbol: () -> Symbol, @ViewBuilder title: () -> Title,
    @ViewBuilder detail: () -> Detail = { EmptyView() }, @ViewBuilder action: () -> Action = { EmptyView() },
    @ViewBuilder status: () -> Status = { EmptyView() }
  ) {
    self.symbol = symbol()
    self.title = title()
    self.detail = detail()
    self.action = action()
    self.status = status()
  }

  var body: some View {
    HStack(spacing: editorStyle.spacing.s) {
      RowColumn(alignment: .leading) { symbol }
        .accessibilityHidden(true)
      title
      Spacer(minLength: .zero)
      detail
      RowColumn { action }
      RowColumn { status }
    }
    .font(chromeFont(editorStyle.buttons.captionStyle))
  }
}

/// One symbol column of a ``RowHeader``: a column of the symbol column width
/// of the style, with its content at its center. The column at the leading
/// edge of a row holds its content at its leading edge instead, so that its
/// symbol starts where the text of the row below starts.
///
/// The column has the width also with no content, and it has no height. Its
/// content does not change the height of the header line.
struct RowColumn<Content: View>: View {
  /// Where the content stands in the column.
  var alignment: Alignment = .center

  /// The content of the column.
  @ViewBuilder let content: Content

  var body: some View {
    // A view with no content lays out nothing, also with a frame. The clear
    // color keeps the column.
    Color.clear
      .frame(height: .zero)
      .symbolColumn()
      .overlay(alignment: alignment) { content.fixedSize() }
  }
}

/// A line of controls in the symbol columns of a ``RowHeader``, from the
/// leading edge: the first control stands in the symbol column of the header
/// line above it, and each next control stands one column and one small
/// spacing after the control before it. The row of the tool buttons of a
/// message is such a line (``MessageActionsLayout``).
///
/// The line has the height of the title of a header line, and its controls
/// add no height, as the symbol columns of a header line. Thus the space
/// below the line in a row card is the inset of the card.
struct RowColumnLine<Content: View>: View {
  /// The controls.
  @ViewBuilder let content: Content

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.chromeFont) private var chromeFont

  var body: some View {
    HStack(spacing: editorStyle.spacing.s) {
      Group(subviews: content) { controls in
        ForEach(controls) { control in
          RowColumn(alignment: .leading) { control }
        }
      }
      // A text with no width, which gives the line the height of a title.
      RowTitle(" ")
        .fixedSize()
        .frame(width: .zero)
        .hidden()
        .accessibilityHidden(true)
    }
    .font(chromeFont(editorStyle.buttons.captionStyle))
  }
}

/// The title of a ``RowHeader``: one line of text, cut in its middle when the
/// line has no room for it.
struct RowTitle: View {
  /// The look of a title.
  enum Look {
    /// The name of a row, in the text color of its place.
    case primary

    /// The name of a sender, in the semibold weight.
    case sender

    /// A label, such as the title of a section or of a thought, in the
    /// secondary text color of the theme.
    case secondary
  }

  /// The text.
  let text: Text

  /// The look.
  let look: Look

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.chromeFont) private var chromeFont
  @Environment(\.themeSecondary) private var themeSecondary

  /// Makes a title of a text.
  ///
  /// - Parameters:
  ///   - text: The text.
  ///   - look: The look.
  init(_ text: Text, look: Look = .primary) {
    self.text = text
    self.look = look
  }

  /// Makes a title of a string, which the title shows as written.
  ///
  /// - Parameters:
  ///   - title: The string.
  ///   - look: The look.
  init(_ title: String, look: Look = .primary) {
    self.init(Text(verbatim: title), look: look)
  }

  var body: some View {
    switch look {
    case .primary: line
    case .sender: line.font(chromeFont(editorStyle.buttons.captionStyle).weight(.semibold))
    case .secondary: line.foregroundStyle(themeSecondary)
    }
  }

  /// The text on one line.
  private var line: some View {
    text
      .lineLimit(1)
      .truncationMode(.middle)
  }
}

/// A short text in the detail slot of a ``RowHeader``: one line in the
/// caption font and the secondary text color of the theme.
struct RowDetail: View {
  /// The text.
  let text: Text

  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.themeSecondary) private var themeSecondary

  /// Makes a detail of a text.
  ///
  /// - Parameter text: The text.
  init(_ text: Text) {
    self.text = text
  }

  var body: some View {
    text
      .font(editorTheme.font(for: .ui, style: .caption))
      .foregroundStyle(themeSecondary)
      .lineLimit(1)
      .truncationMode(.head)
  }
}

/// The chevron of a row that expands, for the action slot of a
/// ``RowHeader``: the disclosure symbol of EditorKit, which points down while
/// the row is open.
struct RowChevron: View {
  /// The number of degrees in a quarter turn.
  static let quarterTurnDegrees: Double = 90

  /// The rotation of the chevron while the row is open: a quarter turn, so
  /// that the chevron points down.
  static let expandedAngle = Angle.degrees(quarterTurnDegrees)

  /// Whether the row is open.
  let isExpanded: Bool

  var body: some View {
    EditorSymbolImage(.action(.disclosure))
      .rotationEffect(isExpanded ? Self.expandedAngle : .zero)
  }
}

/// A tool button of a row, for the action slot of a ``RowHeader``, such as
/// Copy: an EditorKit `EditorPlainButton` with a symbol only. The title is
/// the help tag and the accessibility label of the button.
struct RowToolButton: View {
  /// The title.
  let title: String

  /// The SF Symbol name.
  let systemImage: String

  /// The action of a press.
  let action: @MainActor () -> Void

  /// Makes a tool button.
  ///
  /// - Parameters:
  ///   - title: The title.
  ///   - systemImage: The SF Symbol name.
  ///   - action: The action of a press.
  init(_ title: String, systemImage: String, action: @escaping @MainActor () -> Void) {
    self.title = title
    self.systemImage = systemImage
    self.action = action
  }

  var body: some View {
    EditorPlainButton(title, action: action) {
      EditorSymbolImage(systemName: systemImage, tone: .neutral)
        .contentShape(Rectangle())
    }
    .help(title)
  }
}

/// The symbol of a status, for the status slot of a ``RowHeader``, with the
/// one animation rule of each status symbol of the kit.
///
/// - A change of the symbol shows the replace transition.
/// - The symbol bounces when the status becomes done.
/// - A status that goes on fades with a Core Animation animation
///   (``LiveGlyphPulse``), so no row shows a separate spinner, and the main
///   thread does no work for a frame. EditorKit's `liveSymbolEffect` keeps
///   the main thread busy for as long as it runs.
///
/// Under Reduce Motion the glyph removes each symbol effect and does not
/// fade.
///
/// The glyph has no accessibility element of its own. ``StatusSymbol`` and
/// ``OutputExitLabel`` add theirs.
struct StatusGlyph: View {
  /// The SF Symbol name.
  let systemImage: String

  /// The tone of the symbol.
  let tone: EditorSymbol.Tone

  /// Whether the status goes on.
  let isLive: Bool

  /// Whether the status is done.
  let isDone: Bool

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  /// Makes the glyph of a symbol.
  ///
  /// - Parameters:
  ///   - systemImage: The SF Symbol name.
  ///   - tone: The tone of the symbol.
  ///   - isLive: Whether the status goes on.
  ///   - isDone: Whether the status is done.
  init(systemImage: String, tone: EditorSymbol.Tone, isLive: Bool = false, isDone: Bool = false) {
    self.systemImage = systemImage
    self.tone = tone
    self.isLive = isLive
    self.isDone = isDone
  }

  /// Makes the glyph of an EditorKit status.
  ///
  /// - Parameter status: The status.
  init(_ status: EditorStatus) {
    self.init(
      systemImage: status.systemImage, tone: status.tone, isLive: status.isLive,
      isDone: status.systemImage == EditorSymbol.status(.completed).systemImage)
  }

  var body: some View {
    EditorSymbolImage(systemName: systemImage, tone: tone)
      .contentTransition(.symbolEffect(.replace))
      .symbolEffect(.bounce, value: isDone)
      .symbolEffectsRemoved(reduceMotion)
      .opacity(pulses ? 0 : 1)
      .overlay {
        if pulses {
          LiveGlyphPulse(systemImage: systemImage, tone: tone)
            .accessibilityHidden(true)
        }
      }
  }

  /// Whether the Core Animation fade shows the live status: a status that
  /// goes on, with Reduce Motion off.
  private var pulses: Bool {
    isLive && !reduceMotion
  }
}

// MARK: - The card of a row

extension EnvironmentValues {
  /// The inset of the row card around this view, or `nil` for a view that is
  /// in no card (``SwiftUI/View/rowCard(fill:)``).
  @Entry var rowCardInset: CGFloat? = nil

  /// Whether the bottom of this view is the bottom of the content of its
  /// card. The default is `false`.
  ///
  /// The view that owns a card sets the value on the last view of the card.
  /// A view that stacks views gives the value to its last view only. A
  /// section of a card (``SwiftUI/View/rowCardSection(fill:)``) at the end of
  /// its card has no padding and no rule below it: the padding of the card
  /// is below it.
  @Entry var rowCardTail = false

  /// Whether a section of a card stands directly after this section. The
  /// default is `false`. This section then shows no rule below it: the rule
  /// above the next section divides the two.
  @Entry var rowCardSectionJoinsNext = false
}

/// The box of each row of a conversation: the tile padding of the style on
/// each edge, and the inline edge of EditorKit with the large radius (the
/// user, 2026-12-06).
///
/// Each row kind takes its box from this modifier, so each row has one
/// inset, one edge and one radius. The card has no fill. Only the terminal
/// background of a theme fills a card (``TerminalBlockFrame``).
///
/// A view in a card that also asks for a card gets none: a box does not
/// stand in a box. Such a view shows its content with no padding and no edge.
struct RowCard: ViewModifier {
  /// The fill of the card, or `nil` for a card with no fill.
  let fill: Color?

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.rowCardInset) private var outerInset

  func body(content: Content) -> some View {
    if outerInset != nil {
      content
    } else {
      let shape = EditorSurface.shape(radius: editorStyle.radii.l)
      content
        .padding(editorStyle.tile.padding)
        .environment(\.rowCardInset, editorStyle.tile.padding)
        .background(fill ?? .clear, in: shape)
        .modifier(RowCardEdge())
    }
  }
}

/// The edge of a row card: the inline edge of EditorKit in the surface shape
/// with the large radius of the style. ``RowCard`` and the flat form of a
/// static row draw the edge with this modifier, so the two have one look.
///
/// The stroke of the edge is in the frame of the card
/// (`inlineEdge(in:)`, a border stroke). A stroke with its middle on the edge
/// goes half its width out of the card. A list then cuts the stroke at its
/// side, and the frame of the row that an assistive app reads is larger than
/// the row.
struct RowCardEdge: ViewModifier {
  @Environment(\.editorStyle) private var editorStyle

  func body(content: Content) -> some View {
    content.inlineEdge(in: EditorSurface.shape(radius: editorStyle.radii.l))
  }
}

/// A section of a row card: a block with a header line of its own, such as a
/// code block or the output of a command, in the whole width of its card
/// (the user, 2026-12-06).
///
/// A section is not a box in a box. It goes out of the inset of the card at
/// the leading and the trailing edge (``RowCardSectionOutset``), and it has
/// that inset as its own padding. Thus the header line of the section has the columns of the header
/// line of the card. A rule in the whole width of the card stands above the
/// section, and below it when other content follows
/// (``SwiftUI/EnvironmentValues/rowCardTail``,
/// ``SwiftUI/EnvironmentValues/rowCardSectionJoinsNext``).
///
/// The same view outside a card is a card of its own (``RowCard``).
struct RowCardSection: ViewModifier {
  /// The fill of the block, or `nil` for a block with no fill.
  let fill: Color?

  @Environment(\.rowCardInset) private var cardInset
  @Environment(\.rowCardTail) private var isTail
  @Environment(\.rowCardSectionJoinsNext) private var joinsNext

  func body(content: Content) -> some View {
    if let cardInset {
      content
        .environment(\.rowCardTail, false)
        .environment(\.rowCardSectionJoinsNext, false)
        .padding([.horizontal, .top], cardInset)
        .padding(.bottom, isTail ? .zero : cardInset)
        .background(fill ?? .clear)
        .overlay(alignment: .top) { RowCardRule(edge: .top) }
        .overlay(alignment: .bottom) {
          if !isTail && !joinsNext {
            RowCardRule(edge: .bottom)
          }
        }
    } else {
      content.modifier(RowCard(fill: fill))
    }
  }
}

/// Puts a section of a row card (``RowCardSection``) out of the inset of its
/// card at the leading and the trailing edge, so the section has the whole
/// width of the card. Outside a card, the modifier changes nothing.
///
/// A view applies ``RowCardSection`` first, then the modifiers that need the
/// frame of the whole section, such as its accessibility element, and then
/// this modifier.
struct RowCardSectionOutset: ViewModifier {
  @Environment(\.rowCardInset) private var cardInset

  func body(content: Content) -> some View {
    content.padding(.horizontal, -(cardInset ?? .zero))
  }
}

/// The rule between two sections of a row card: a system `Divider` with its
/// middle on an edge of the section, so the rule takes no space.
struct RowCardRule: View {
  /// The edge of the section that the rule stands on.
  let edge: VerticalEdge

  var body: some View {
    let alignment: VerticalAlignment = edge == .top ? .top : .bottom
    Divider()
      .alignmentGuide(alignment) { line in line[VerticalAlignment.center] }
  }
}

extension View {
  /// Puts this row in the box of a row of a conversation (``RowCard``).
  ///
  /// - Parameter fill: The fill of the card, or `nil` for a card with no
  ///   fill.
  /// - Returns: The row in its card, or the row with no change when it is
  ///   in a card.
  func rowCard(fill: Color? = nil) -> some View {
    modifier(RowCard(fill: fill))
  }

  /// Draws the edge of a row card on this view, with no padding
  /// (``RowCardEdge``).
  ///
  /// - Returns: The view with the edge.
  func rowCardEdge() -> some View {
    modifier(RowCardEdge())
  }

  /// Makes this block a section of the row card around it, or a row card of
  /// its own when it is in no card (``RowCardSection``).
  ///
  /// - Parameter fill: The fill of the block, or `nil` for a block with no
  ///   fill.
  /// - Returns: The section, or the card.
  ///
  /// Apply ``rowCardSectionOutset()`` after this modifier, and after the
  /// modifiers that need the frame of the whole section.
  func rowCardSection(fill: Color? = nil) -> some View {
    modifier(RowCardSection(fill: fill))
  }

  /// Puts this section of a row card out of the inset of its card, so it
  /// has the whole width of the card (``RowCardSectionOutset``).
  ///
  /// - Returns: The section in the whole width of its card.
  func rowCardSectionOutset() -> some View {
    modifier(RowCardSectionOutset())
  }
}
