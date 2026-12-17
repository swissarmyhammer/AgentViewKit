import EditorCommandsUI
import EditorStyle
import EditorSwiftUI
import FoundationModelsACPClient
import SwiftUI
import os

/// The flat form of a static row of a thread: the pictures of the row in one
/// layout, in a frame of the exact height of the row (card ^9ync5h3).
///
/// While the rows move, or while a row waits in the
/// ``TranscriptRowMountQueue``, a row with an exact height, a picture of each
/// text part and a picture of each chrome line shows this one view in place
/// of the views of its real row. The view holds no button, no label, no
/// command scope and no accessibility view of the row: each part is an
/// image at the place that the chrome rule of the row gives it
/// (``TranscriptFlatRowPlan``). The text parts are the pictures that
/// EditorKit drew off the main thread, and the chrome lines are pictures of
/// the real views of the lines (``TranscriptChromePictures``).
///
/// The view is one accessibility element, with the text of each part of the
/// row as its label. A press of the mouse on a row that waits at rest, a
/// right click on it, and a press or the focus of an assistive app, make
/// the row real at once (``TranscriptStillInteraction``), as on the still
/// view of a text slot. A real move of the mouse into the row makes it real
/// too (``TranscriptRowElement``, card ^y4ym5m4).
struct TranscriptFlatRow: View {
  /// The start of the ``BodyEvaluationCounter`` key of each flat row.
  static let counterKeyPrefix = "flat-row-"

  /// The row key of the entry of the row.
  let rowKey: String

  /// The parts of the row and their places.
  let plan: TranscriptFlatRowPlan

  /// The pictures of the chrome lines of the thread.
  let chrome: TranscriptChromePictures

  /// The message entry of a message row, whose look the line of its
  /// message actions draws, or `nil` for another row.
  let message: MessageEntry?

  /// The ``BodyEvaluationCounter`` key of the flat row of a row key.
  ///
  /// - Parameter rowKey: The row key of the entry.
  /// - Returns: `flat-row-<rowKey>`.
  static func counterKey(for rowKey: String) -> String {
    BodyEvaluationKey.make(prefix: counterKeyPrefix, id: rowKey)
  }

  var body: some View {
    #if DEBUG
      BodyEvaluationCounter.note(Self.counterKey(for: rowKey))
    #endif
    let leaves = plan.leaves
    return TranscriptFlatRowLayout(rowKey: rowKey, frames: leaves.map(\.frame), size: plan.size) {
      ForEach(leaves.indices, id: \.self) { index in
        TranscriptFlatLeafView(leaf: leaves[index], chrome: chrome, message: message)
      }
    }
    .contentShape(Rectangle())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: plan.spokenText))
    .modifier(TranscriptStillInteraction())
  }
}

/// One part of a flat row at its place: a picture of a text part, a picture
/// of a chrome line, the edge of the card of the row, or a rule of a section
/// of the card (card ^9ync5h3).
struct TranscriptFlatLeaf {
  /// What a part of a flat row draws.
  enum Kind {
    /// The picture of a text part, and the text of the part.
    case picture(EditorStaticRendering, text: String)

    /// The picture of a chrome line.
    case chrome(TranscriptChromeLine)

    /// The edge of the card of a row (`rowCard(fill:)`).
    case card

    /// The rule above or below a section of a card
    /// (`rowCardSection(fill:)`), in a place with no height.
    case rule
  }

  /// What the part draws.
  let kind: Kind

  /// The place of the part in the row.
  let frame: CGRect
}

/// The parts of a flat row and their places, from the layout tree of the
/// chrome rule of the row (``TranscriptRowNode``, card ^9ync5h3).
///
/// The plan places each node where the views of the real row place it: a
/// stack puts its spacing between its views, an inset pads its view on each
/// edge, a card pads its view and has its edge, and a section of a card
/// goes out of the inset of the card and has its rules.
/// A text part takes the size of its picture, which has the measured height
/// of the part, and a chrome line takes the whole width of its place and the
/// height of the rule. The edge of a card comes after its views, as the edge
/// of the real card lies over the card.
struct TranscriptFlatRowPlan {
  /// The parts, in the order that the row draws them.
  let leaves: [TranscriptFlatLeaf]

  /// The size of the row: the width of the row and its exact height.
  let size: CGSize

  /// The largest difference between the height of the plan and the exact
  /// height of the row, in points.
  static let heightTolerance: CGFloat = 0.5

  /// The plan of a row, or `nil` when the flat form cannot draw the row.
  ///
  /// The flat form draws a row only when each text part of the tree has a
  /// picture, each chrome view of the tree is a chrome line that the form
  /// draws (``TranscriptChromeLine/isStill``), and the tree has no line of
  /// views side by side and no narrowed view. The height of the plan must
  /// be the exact height of the row, so the row does not move when it
  /// becomes real.
  ///
  /// - Parameters:
  ///   - node: The layout tree of the row.
  ///   - width: The width of the row.
  ///   - height: The exact height of the row.
  ///   - picture: The picture of a text part of the row, or `nil` when the
  ///     cache has none.
  /// - Returns: The plan.
  static func make(
    node: TranscriptRowNode, width: CGFloat, height: CGFloat,
    picture: (TranscriptTextPart) -> EditorStaticRendering?
  ) -> TranscriptFlatRowPlan? {
    withoutActuallyEscaping(picture) { picture in
      var placer = TranscriptFlatPlacer(picture: picture)
      guard let placed = placer.place(node, at: .zero, width: width),
        abs(placed - height) <= heightTolerance
      else { return nil }
      return TranscriptFlatRowPlan(leaves: placer.leaves, size: CGSize(width: width, height: height))
    }
  }
}

/// Places the nodes of a layout tree for a ``TranscriptFlatRowPlan``.
private struct TranscriptFlatPlacer {
  /// The picture of a text part, or `nil` when the cache has none.
  let picture: (TranscriptTextPart) -> EditorStaticRendering?

  /// The parts that the placer placed, in draw order.
  private(set) var leaves: [TranscriptFlatLeaf] = []

  /// Makes a placer.
  ///
  /// - Parameter picture: The picture of a text part.
  init(picture: @escaping (TranscriptTextPart) -> EditorStaticRendering?) {
    self.picture = picture
  }

  /// Places a node and the nodes in it.
  ///
  /// - Parameters:
  ///   - node: The node.
  ///   - origin: The top leading corner of the place of the node.
  ///   - width: The width of the place of the node.
  /// - Returns: The height of the node, or `nil` when the flat form cannot
  ///   draw it.
  mutating func place(_ node: TranscriptRowNode, at origin: CGPoint, width: CGFloat) -> CGFloat? {
    switch node {
    case .text(let part): placeText(part, at: origin)
    case .chrome(let height, let line): placeChrome(line, at: origin, size: CGSize(width: width, height: height))
    case .stack(let nodes, let spacing): placeStack(nodes, spacing: spacing, at: origin, width: width)
    case .inset(let node, let padding): placeInset(node, padding: padding, at: origin, width: width)
    case .space(let height): height
    case .card(let node, let padding): placeCard(node, padding: padding, at: origin, width: width)
    case .section(let node, let inset, let end): placeSection(node, inset: inset, end: end, at: origin, width: width)
    case .line, .narrowed: nil
    }
  }

  /// Places the picture of a text part.
  ///
  /// - Parameters:
  ///   - part: The text part.
  ///   - origin: The top leading corner of its place.
  /// - Returns: The height of the picture, or `nil` with no picture.
  private mutating func placeText(_ part: TranscriptTextPart, at origin: CGPoint) -> CGFloat? {
    guard let rendering = picture(part), rendering.image != nil else { return nil }
    leaves.append(
      TranscriptFlatLeaf(kind: .picture(rendering, text: part.text), frame: CGRect(origin: origin, size: rendering.size)))
    return rendering.size.height
  }

  /// Places a chrome line.
  ///
  /// - Parameters:
  ///   - line: The chrome line, or `nil` for a view that the flat form does
  ///     not draw.
  ///   - origin: The top leading corner of its place.
  ///   - size: The size of its place.
  /// - Returns: The height of the line, or `nil` when the flat form does
  ///   not draw it.
  private mutating func placeChrome(_ line: TranscriptChromeLine?, at origin: CGPoint, size: CGSize) -> CGFloat? {
    guard let line, line.isStill else { return nil }
    leaves.append(TranscriptFlatLeaf(kind: .chrome(line), frame: CGRect(origin: origin, size: size)))
    return size.height
  }

  /// Places the views of a stack, one below the other.
  ///
  /// - Parameters:
  ///   - nodes: The views.
  ///   - spacing: The spacing between two views.
  ///   - origin: The top leading corner of the stack.
  ///   - width: The width of the stack.
  /// - Returns: The height of the stack.
  private mutating func placeStack(
    _ nodes: [TranscriptRowNode], spacing: CGFloat, at origin: CGPoint, width: CGFloat
  ) -> CGFloat? {
    var y = origin.y
    for (index, node) in nodes.enumerated() {
      y += index == .zero ? .zero : spacing
      guard let height = place(node, at: CGPoint(x: origin.x, y: y), width: width) else { return nil }
      y += height
    }
    return y - origin.y
  }

  /// Places a view with a padding on each edge.
  ///
  /// - Parameters:
  ///   - node: The view.
  ///   - padding: The padding of one edge.
  ///   - origin: The top leading corner of the padded view.
  ///   - width: The width of the padded view.
  /// - Returns: The height of the padded view.
  private mutating func placeInset(
    _ node: TranscriptRowNode, padding: CGFloat, at origin: CGPoint, width: CGFloat
  ) -> CGFloat? {
    let both = padding * TranscriptRowNode.paddedEdgesPerAxis
    let inner = CGPoint(x: origin.x + padding, y: origin.y + padding)
    return place(node, at: inner, width: width - both).map { $0 + both }
  }

  /// Places a view in a row card, and the edge of the card over it.
  ///
  /// - Parameters:
  ///   - node: The view.
  ///   - padding: The padding of the card.
  ///   - origin: The top leading corner of the card.
  ///   - width: The width of the card.
  /// - Returns: The height of the card.
  private mutating func placeCard(
    _ node: TranscriptRowNode, padding: CGFloat, at origin: CGPoint, width: CGFloat
  ) -> CGFloat? {
    guard let height = placeInset(node, padding: padding, at: origin, width: width) else { return nil }
    leaves.append(TranscriptFlatLeaf(kind: .card, frame: CGRect(x: origin.x, y: origin.y, width: width, height: height)))
    return height
  }

  /// Places a view in a section of a row card, and the rules of the section.
  ///
  /// - Parameters:
  ///   - node: The view.
  ///   - inset: The inset of the card.
  ///   - end: What stands below the section.
  ///   - origin: The top leading corner of the place of the section in the
  ///     content of the card.
  ///   - width: The width of that place.
  /// - Returns: The height of the section.
  private mutating func placeSection(
    _ node: TranscriptRowNode, inset: CGFloat, end: TranscriptRowNode.SectionEnd, at origin: CGPoint, width: CGFloat
  ) -> CGFloat? {
    guard let inner = place(node, at: CGPoint(x: origin.x, y: origin.y + inset), width: width) else { return nil }
    let height = inset + inner + end.padding(inset: inset)
    let ruleWidth = width + inset * TranscriptRowNode.paddedEdgesPerAxis
    let rules = end == .rule ? [origin.y, origin.y + height] : [origin.y]
    for y in rules {
      leaves.append(
        TranscriptFlatLeaf(kind: .rule, frame: CGRect(x: origin.x - inset, y: y, width: ruleWidth, height: .zero)))
    }
    return height
  }
}

extension TranscriptFlatRowPlan {
  /// The text of the row for an assistive app: the text of each part, in
  /// order, one part on each line.
  var spokenText: String {
    leaves.compactMap { leaf -> String? in
      switch leaf.kind {
      case .picture(_, let text): text
      case .chrome(let line): line.spokenText
      case .card, .rule: nil
      }
    }.filter { !$0.isEmpty }.joined(separator: "\n")
  }
}

/// The layout of a flat row: each part at its place, in a frame of the size
/// of the row (card ^9ync5h3).
///
/// The layout asks no part for its size: it gives the row its size, and it
/// places each part with the size of its place.
///
/// The layout has no alignment guide of its own (``GuidelessLayout``): the
/// default guides of a part would ask the part for its size.
struct TranscriptFlatRowLayout: GuidelessLayout {
  /// The start of the ``BodyEvaluationCounter`` key of the layouts of each
  /// flat row.
  static let counterKeyPrefix = "flat-row-layout-"

  /// The row key of the entry of the row.
  let rowKey: String

  /// The place of each part, in the order of the parts.
  let frames: [CGRect]

  /// The size of the row.
  let size: CGSize

  /// The ``BodyEvaluationCounter`` key of the size computations and the
  /// placements of the flat row of a row key.
  ///
  /// - Parameter rowKey: The row key of the entry.
  /// - Returns: `flat-row-layout-<rowKey>`.
  @MainActor static func counterKey(for rowKey: String) -> String {
    BodyEvaluationKey.make(prefix: counterKeyPrefix, id: rowKey)
  }

  /// The size of the row, at the proposed width.
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    noteLayout()
    return CGSize(width: proposal.width ?? size.width, height: size.height)
  }

  /// Places each part at its place, with the size of its place.
  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    noteLayout()
    for (subview, frame) in zip(subviews, frames) {
      let origin = CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY)
      subview.place(at: origin, anchor: .topLeading, proposal: ProposedViewSize(frame.size))
    }
  }

  /// Notes one size computation or placement of the row.
  private func noteLayout() {
    #if DEBUG
      MainActor.assumeIsolated { BodyEvaluationCounter.note(Self.counterKey(for: rowKey)) }
    #endif
  }
}

/// The view of one part of a flat row (card ^9ync5h3).
struct TranscriptFlatLeafView: View {
  /// The part.
  let leaf: TranscriptFlatLeaf

  /// The pictures of the chrome lines of the thread.
  let chrome: TranscriptChromePictures

  /// The message entry of a message row, or `nil` for another row.
  let message: MessageEntry?

  var body: some View {
    switch leaf.kind {
    case .picture(let rendering, let text): StaticPictureView(rendering, text: text)
    case .chrome(.messageActions(nil)):
      TranscriptMessageActionsLine(entry: message, size: leaf.frame.size, chrome: chrome)
    case .chrome(.timeLine(let startedAt, let duration)):
      TranscriptFlatTimeLine(startedAt: startedAt, duration: duration, size: leaf.frame.size)
    case .chrome(let line): TranscriptChromeLineView(line: line, size: leaf.frame.size, chrome: chrome)
    case .card: Color.clear.rowCardEdge()
    case .rule: Divider().frame(height: .zero)
    }
  }
}

/// The time line of a flat row, at the size of its place (card ^s1v4y7m).
///
/// The view is the real ``EntryTimingLine`` with the inset of a row card, as
/// the time slot of a real row gives it. It is a leaf of the flat row, so a
/// row with a time is one flat view, with no stack and no slot around it,
/// and the flat form stays on when the times show.
struct TranscriptFlatTimeLine: View {
  /// The start time, or `nil` when the entry has none.
  let startedAt: Date?

  /// The duration, in seconds, or `nil` when the entry has no end time.
  let duration: TimeInterval?

  /// The size of the place of the line.
  let size: CGSize

  @Environment(\.editorStyle) private var editorStyle

  var body: some View {
    EntryTimingLine(startedAt: startedAt, duration: duration, identifier: "")
      .environment(\.entryTimingInset, editorStyle.tile.padding)
      .frame(width: size.width, height: size.height, alignment: .topLeading)
  }
}

/// The picture of the row of the message actions of a flat message row,
/// with the look of the row (card ^grwk69d).
///
/// The chrome rule of a message does not know the buttons of the row and
/// their states: they come from the environment of the row, as the real
/// ``MessageActions`` row reads them (``MessageActions/EnvironmentContext``). This
/// view reads them, so only this view of the flat row observes the session
/// and the command scope, and it draws the line with that look
/// (``TranscriptChromeLine/messageActions(_:)``). Each later row with the
/// same look shows the kept picture.
struct TranscriptMessageActionsLine: View {
  /// The message entry of the row, or `nil` when the row is not a message.
  let entry: MessageEntry?

  /// The size of the place of the line.
  let size: CGSize

  /// The pictures of the chrome lines of the thread.
  let chrome: TranscriptChromePictures

  /// The log of a line of a row that is not a message.
  private static let logger = Logger(subsystem: "AgentViewKit", category: "TranscriptMessageActionsLine")

  /// The values of the environment that set the buttons of the row.
  @MessageActions.EnvironmentContext private var context

  var body: some View {
    if let entry {
      TranscriptChromeLineView(line: .messageActions(context.look(for: entry)), size: size, chrome: chrome)
    } else {
      Color.clear.frame(width: size.width, height: size.height).onAppear(perform: Self.noteNoMessage)
    }
  }

  /// Records a line of the message actions in a row that is not a message:
  /// the line stays clear.
  private static func noteNoMessage() {
    assertionFailure("a flat row that is not a message has a line of message actions")
    logger.error("a flat row that is not a message has a line of message actions; the line stays clear")
  }
}

/// The picture of one chrome line of a flat row, at the size of its place
/// (card ^9ync5h3).
///
/// The view reads the whole environment of the row, so the picture of the
/// real view of the line has the theme, the fonts and the colors of the
/// row. The picture is larger than the place by ``TranscriptChromePictures/bleed``
/// on each edge, so a part of the line that the real view draws past its
/// frame, such as the separator of a block header, is in the picture too.
///
/// When the renderer cannot draw the line, such as a line that holds a
/// platform view, the view shows the real view of the line with no hit
/// test in place of a picture, so the row never shows the placeholder of
/// the renderer.
struct TranscriptChromeLineView: View {
  /// The chrome line.
  let line: TranscriptChromeLine

  /// The size of the place of the line.
  let size: CGSize

  /// The pictures of the chrome lines of the thread.
  let chrome: TranscriptChromePictures

  @Environment(\.self) private var environment

  var body: some View {
    let image = chrome.image(of: line, size: size, environment: environment)
    Color.clear
      .frame(width: size.width, height: size.height)
      .overlay(alignment: .topLeading) {
        if let image {
          Image(image, scale: environment.displayScale, label: Text(verbatim: line.spokenText))
            .offset(x: -TranscriptChromePictures.bleed, y: -TranscriptChromePictures.bleed)
        } else {
          line.view
            .frame(width: size.width, height: size.height, alignment: .topLeading)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
      }
  }
}

/// The pictures of the chrome lines of the flat rows of a thread, by line,
/// size and appearance, with a bound on the bytes of their bitmaps (card
/// ^9ync5h3).
///
/// The first flat row that shows a line draws the real view of the line
/// (``TranscriptChromeLine/view``) with SwiftUI's `ImageRenderer`, in the
/// environment of the row. Each later row with the same line, size and
/// appearance shows the kept picture, so the lines that each row of a
/// kind has, such as the role header of a message, the header of a code
/// block of one language or the header of a closed thought, draw one time.
@MainActor final class TranscriptChromePictures {
  /// The key of a picture: the line, the size of its place and the
  /// appearance of the row.
  private struct Key: Hashable {
    /// The line.
    let line: TranscriptChromeLine

    /// The width of the place of the line.
    let width: CGFloat

    /// The height of the place of the line.
    let height: CGFloat

    /// The color scheme and the scale of the row.
    let appearance: TranscriptTextAppearance
  }

  /// The margin of a picture past each edge of the place of its line, in
  /// points.
  static let bleed: CGFloat = 8

  /// The default of the most mebibytes of the bitmaps of the pictures. A
  /// header line of 700 × 30 points at a scale of 2 takes about 0.4 MiB.
  static let defaultMebibytes = 16

  /// The start of the ``BodyEvaluationCounter`` key of each drawn picture.
  static let counterKeyPrefix = "chrome-picture-"

  /// The log of a line that the renderer did not draw.
  private static let logger = Logger(subsystem: "AgentViewKit", category: "TranscriptChromePictures")

  /// The kept pictures, the newest last.
  private var pictures = TranscriptPictureCache<Key, CGImage>(
    byteLimit: defaultMebibytes * TranscriptRowHeightWorker.bytesPerMebibyte)

  /// The keys of the lines that the renderer cannot draw, so the renderer
  /// does not try them again.
  private var undrawable: Set<Key> = []

  /// Makes the pictures with no picture.
  init() {}

  /// The ``BodyEvaluationCounter`` key of each picture that the renderer
  /// draws of a line.
  ///
  /// - Parameter line: The line.
  /// - Returns: `chrome-picture-<line>`.
  static func counterKey(for line: TranscriptChromeLine) -> String {
    BodyEvaluationKey.make(prefix: counterKeyPrefix, id: String(describing: line))
  }

  /// The picture of a line at a size in an environment: the kept picture,
  /// or a new picture of the real view of the line.
  ///
  /// - Parameters:
  ///   - line: The line.
  ///   - size: The size of the place of the line.
  ///   - environment: The environment of the row.
  /// - Returns: The picture, or `nil` when the renderer cannot draw the
  ///   line.
  func image(of line: TranscriptChromeLine, size: CGSize, environment: EnvironmentValues) -> CGImage? {
    let appearance = TranscriptTextAppearance(colorScheme: environment.colorScheme, scale: environment.displayScale)
    let key = Key(line: line, width: size.width, height: size.height, appearance: appearance)
    if let kept = pictures[key] {
      return kept
    }
    if undrawable.contains(key) || !line.hasPicture(in: environment) {
      return nil
    }
    guard let image = render(line, size: size, environment: environment) else {
      Self.logger.error(
        "the renderer cannot draw the chrome line \(String(describing: line), privacy: .public); the row shows its real view"
      )
      undrawable.insert(key)
      return nil
    }
    pictures.insert(image, forKey: key)
    return image
  }

  /// Drops each picture, such as for a new theme.
  func removeAll() {
    pictures.removeAll()
    undrawable.removeAll()
  }

  /// Draws the real view of a line at a size, with the bleed on each edge.
  ///
  /// - Parameters:
  ///   - line: The line.
  ///   - size: The size of the place of the line.
  ///   - environment: The environment of the row.
  /// - Returns: The picture, or `nil` when the renderer cannot draw the
  ///   line.
  private func render(_ line: TranscriptChromeLine, size: CGSize, environment: EnvironmentValues) -> CGImage? {
    #if DEBUG
      BodyEvaluationCounter.note(Self.counterKey(for: line))
    #endif
    return Self.picture(of: line.pictureView, size: size, environment: environment)
  }

  /// Draws a view at a size, with the bleed on each edge.
  ///
  /// `ImageRenderer` cannot draw a platform view, such as an AppKit
  /// control: in its place, it draws a yellow box with a red prohibited
  /// sign. A picture with that placeholder is not a picture of the view.
  ///
  /// - Parameters:
  ///   - content: The view.
  ///   - size: The size of the place of the view.
  ///   - environment: The environment of the row.
  /// - Returns: The picture, or `nil` when the renderer draws nothing or
  ///   draws the placeholder.
  static func picture(of content: some View, size: CGSize, environment: EnvironmentValues) -> CGImage? {
    let renderer = ImageRenderer(
      content: content
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .padding(bleed)
        .environment(\.self, environment))
    renderer.scale = environment.displayScale
    guard let image = renderer.cgImage, !RendererPlaceholder.isIn(image) else { return nil }
    return image
  }
}

extension TranscriptChromeLine {
  /// The real view of the line, with no action: the view that the real row
  /// shows in the place of the line.
  @MainActor @ViewBuilder var view: some View {
    switch self {
    case .messageHeader(let role, let sendState): TranscriptMessageHeaderLine(role: role, sendState: sendState)
    case .messageActions(let look): look.map(MessageActionsLookView.init(look:))
    case .codeBlockHeader(let title, let iconName): CodeBlockHeader(title: title, iconName: iconName) {}
    case .thoughtHeader(let title):
      ReasoningHeader(id: "", title: title, isExpanded: false) {}
    case .toolCallHeader(let header): ToolCallHeaderControl(header: header, title: Text(header.title), identifier: "") {}
    case .timeLine(let startedAt, let duration):
      TranscriptFlatTimeLine(startedAt: startedAt, duration: duration, size: .zero)
    }
  }

  /// The view that the picture of the line draws: the real view, or a view
  /// with the same look and no button for a line whose real view has an
  /// EditorKit button that the renderer cannot draw in a command scope.
  ///
  /// In a command scope, each EditorKit button adds a geometry probe of
  /// EditorKit, a platform view, and `ImageRenderer` draws its yellow
  /// placeholder in place of the button (Testudo, ^pg2npxk). The header of
  /// a tool call draws its label with no button
  /// (``ToolCallStillHeader``), which has the look of the button.
  @MainActor @ViewBuilder var pictureView: some View {
    if case .toolCallHeader(let header) = self {
      ToolCallStillHeader(header: header, title: Text(header.title))
    } else {
      view
    }
  }

  /// Whether the line has a picture in an environment: each line but a
  /// line with an icon button of EditorKit in a command scope. The
  /// renderer cannot draw the geometry probe of the button, and no view
  /// with no button has the look of the icon button. The flat row then
  /// shows the real view of the line.
  ///
  /// - Parameter environment: The environment of the row.
  /// - Returns: `true` when the renderer can draw ``pictureView``.
  @MainActor func hasPicture(in environment: EnvironmentValues) -> Bool {
    guard environment.commandScopePath != nil else { return true }
    switch self {
    case .messageHeader, .toolCallHeader: return true
    case .messageActions(let look): return look == nil
    case .timeLine: return false
    case .codeBlockHeader, .thoughtHeader: return false
    }
  }

  /// Whether the real view of the line holds still, so a picture of it
  /// shows what the real view shows: each line but the header of a live
  /// tool call, whose status symbol moves.
  @MainActor var isStill: Bool {
    guard case .toolCallHeader(let header) = self else { return true }
    return !EditorStatus(header.status).isLive
  }

  /// The text of the line for an assistive app.
  @MainActor var spokenText: String {
    switch self {
    case .messageHeader(let role, let sendState):
      sendState.map { "\(role.title), \(EditorStatus($0).summary)" } ?? role.title
    case .messageActions: ""
    case .codeBlockHeader(let title, _), .thoughtHeader(let title): title
    case .toolCallHeader(let header): ToolCallView.accessibilityLabel(title: header.title, status: header.status)
    case .timeLine(let startedAt, let duration):
      EntryTimingView.accessibilityLabel(startedAt: startedAt, duration: duration) ?? ""
    }
  }
}

/// The placeholder that `ImageRenderer` draws in place of a platform view: a
/// yellow box with a red prohibited sign.
enum RendererPlaceholder {
  /// The least red and green of a pixel of the yellow box, of 255.
  static let leastRedAndGreen: UInt8 = 160

  /// The most blue of a pixel of the yellow box, of 255.
  static let mostBlue: UInt8 = 80

  /// The least alpha of a pixel of the yellow box, of 255.
  static let leastAlpha: UInt8 = 200

  /// Tells if a picture has a pixel of the yellow box.
  ///
  /// No chrome line draws an opaque pure yellow, so one such pixel is the
  /// placeholder.
  ///
  /// - Parameter image: The picture.
  /// - Returns: `true` when an opaque pixel has a high red, a high green and
  ///   a low blue, or when the picture cannot be read.
  static func isIn(_ image: CGImage) -> Bool {
    let width = image.width
    let height = image.height
    var bytes = [UInt8](repeating: 0, count: width * height * 4)
    let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
      guard
        let space = CGColorSpace(name: CGColorSpace.sRGB),
        let context = CGContext(
          data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
          space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
      else { return false }
      context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
      return true
    }
    guard drawn else { return true }
    return stride(from: 0, to: bytes.count, by: 4).contains { index in
      bytes[index + 3] >= leastAlpha && bytes[index] >= leastRedAndGreen && bytes[index + 1] >= leastRedAndGreen
        && bytes[index + 2] <= mostBlue
    }
  }
}

/// The header line of a message in the flat form of a row: the layout of the
/// header line of ``MessageLayout``, with the send state symbol of a user
/// message at its trailing edge.
struct TranscriptMessageHeaderLine: View {
  /// The role of the message.
  let role: MessageRole

  /// The send state of a user message, or `nil` for none.
  let sendState: SendState?

  var body: some View {
    MessageHeaderLine(role: role) {
      if let sendState {
        SendStateSymbol(state: sendState, identifier: "")
      }
    }
  }
}
