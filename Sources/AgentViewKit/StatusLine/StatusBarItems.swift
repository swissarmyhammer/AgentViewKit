import EditorStyle
import EditorTheme
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The items of the status bar of the composer, in the accessory row of
/// ``DefaultPromptAccessory`` (Testudo ^1c29x01, D228).
///
/// The view renders the ``StatusLineDefinition`` of
/// ``SwiftUI/EnvironmentValues/statusBarDefinition`` with the data of the
/// session, as the status line does. Each module of the rendered bar is one
/// item on its own capsule glass, with the text and the span views of the
/// status line (``StatusLinePieceText``). A part that shows only a gauge is
/// a round item, and each other part is a capsule. The gauge of an item has
/// the side ``StatusLineGauge/barSide``. The literal text of the format
/// shows no item, and a module with no value shows no item. The empty gauge
/// of the `context` module before the first `usage` update is a value, so
/// its item shows. With no item, the view shows nothing. An item is not a
/// button (D193 (f)). After the first `usage` update, the item of the
/// `context` module has the hover text of ``helpText(for:usage:locale:)``.
///
/// In a thread scope (``SwiftUI/EnvironmentValues/agentCommandTarget``), the
/// item of the `context` module is the anchor of the context use popover
/// (``ContextUsagePopover``, Testudo D228): a click on it, or its
/// accessibility press action, runs ``AgentCommandVerb/showContextUse``, and
/// the popover shows below the item while the presenter of the scope
/// (``AgentCommandTarget/contextUse``) tells so. Esc or a click outside the
/// popover closes it. Outside a thread scope, the item has no action.
///
/// Each item is one accessibility element with the identifier
/// ``identifier(for:)``.
struct StatusBarItems: View {
  /// The start of the accessibility identifier of each item.
  static let identifierPrefix = "agent-status-bar-"

  /// The session.
  let session: SessionModel

  @Environment(\.statusBarDefinition) private var definition
  @Environment(\.connectionModel) private var connection
  @Environment(\.statusLineHomeFolder) private var homeFolder
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.agentCommandTarget) private var commandTarget

  /// The folder data of the bar. The bar reads the folder only when its
  /// format shows a module that needs it.
  @State private var model = Self.makeModel()

  /// Makes the folder data of a bar: a model that the view makes for
  /// itself (``StatusLineModel/viewModel()``). The kit makes no watcher: the
  /// model has no watcher until the environment gives one.
  ///
  /// - Returns: The model of the bar.
  static func makeModel() -> StatusLineModel {
    StatusLineModel.viewModel()
  }

  /// The accessibility identifier of the item of a module.
  ///
  /// - Parameter module: The module.
  /// - Returns: `agent-status-bar-<module>`.
  static func identifier(for module: StatusLineModuleID) -> String {
    identifierPrefix + module.rawValue
  }

  /// The items of a rendered bar: each part of a module, in order.
  ///
  /// - Parameter rendering: The rendered bar.
  /// - Returns: The parts with a module. The literal text of the format is
  ///   no item.
  static func items(of rendering: StatusLineRendering) -> [StatusLinePiece] {
    rendering.pieces.filter { $0.module != nil }
  }

  /// Tells if a part shows only a gauge, so that its item is a circle.
  ///
  /// - Parameter piece: The part of the module.
  /// - Returns: `true` when each run of the part is a gauge.
  static func isGaugeOnly(_ piece: StatusLinePiece) -> Bool {
    !piece.spans.isEmpty && piece.spans.allSatisfy(\.isGauge)
  }

  /// The hover text of the item of a module.
  ///
  /// - Parameters:
  ///   - module: The module of the item.
  ///   - usage: The last `usage` update of the session, or `nil`.
  ///   - locale: The locale of the number format.
  /// - Returns: For the `context` module with a `usage` update, the title of
  ///   ``ContextUsageChart``, such as "90,000 of 200,000 tokens (45%)".
  ///   Otherwise `nil`.
  static func helpText(for module: StatusLineModuleID, usage: UsageUpdate?, locale: Locale = .current) -> String? {
    guard module == .context, let usage else { return nil }
    return ContextUsageChart(usage: usage).title(locale: locale)
  }

  /// The accessibility value of the item of a part.
  ///
  /// The item combines its children, and SwiftUI puts the value of a child
  /// gauge only in the value description of the item. The item is a text
  /// element with this value of its own, so XCUITest reads the value of the
  /// gauge as `value` (Testudo UI run, D228).
  ///
  /// - Parameter piece: The part of the module.
  /// - Returns: The values of the runs of the part, such as "42% of context
  ///   used", joined with commas. With no value of a run, the help text of
  ///   the part, or `nil`.
  static func accessibilityValue(of piece: StatusLinePiece) -> String? {
    let values = piece.spans.compactMap(\.accessibilityValue)
    return values.isEmpty ? piece.help : values.joined(separator: ", ")
  }

  var body: some View {
    let input = StatusLineView.input(
      session: session, connection: connection, sessionTitle: nil, model: model, homeFolder: homeFolder)
    StatusLineClock(definition: definition, date: input.date) { date in
      HStack(spacing: editorStyle.spacing.s) {
        let rendering = StatusLineRenderer.render(definition, input: input, at: date)
        ForEach(Array(Self.items(of: rendering).enumerated()), id: \.offset) { _, piece in
          item(piece)
        }
      }
    }
    .followsStatusLineFolder(of: session, model: model, definition: definition)
    .environment(\.statusLineGaugeSide, StatusLineGauge.barSide)
  }

  /// One item of the bar: the runs of a module on capsule glass, in the
  /// text style of the status line.
  ///
  /// - Parameter piece: The part of the module.
  /// - Returns: The item.
  @ViewBuilder
  private func item(_ piece: StatusLinePiece) -> some View {
    if let module = piece.module {
      if module == .context, let commandTarget {
        itemContent(piece, module: module)
          .modifier(ContextUseAnchor(session: session, target: commandTarget))
      } else {
        itemContent(piece, module: module)
      }
    }
  }

  /// The look and the accessibility of one item.
  ///
  /// - Parameters:
  ///   - piece: The part of the module.
  ///   - module: The module of the part.
  /// - Returns: The item.
  private func itemContent(_ piece: StatusLinePiece, module: StatusLineModuleID) -> some View {
    StatusLinePieceText(piece: piece)
      .font(editorTheme.font(for: .ui, style: StatusLineContent.textStyle))
      .lineLimit(1)
      .statusBarItemShape(isGauge: Self.isGaugeOnly(piece), padding: editorStyle.spacing.m)
      .capsuleGlass()
      .accessibilityElement(children: .combine)
      // A group element of macOS puts its value only in the value
      // description. A text element keeps it as its value.
      .accessibilityAddTraits(.isStaticText)
      .statusBarItemValue(Self.accessibilityValue(of: piece))
      .statusBarItemHelp(Self.helpText(for: module, usage: session.usage))
      .accessibilityIdentifier(Self.identifier(for: module))
  }
}

/// The context item of the status bar as the anchor of the context use
/// popover (Testudo D228).
///
/// The item adds its anchor to the presenter of the thread scope while it
/// shows, runs ``AgentCommandVerb/showContextUse`` on a click and on its
/// accessibility press action, and shows ``ContextUsagePopover`` while the
/// presenter shows the popover at its anchor. The popover sets the
/// presenter back when Esc or a click outside closes it.
private struct ContextUseAnchor: ViewModifier {
  /// The session of the status bar.
  let session: SessionModel

  /// The target of the thread scope.
  let target: AgentCommandTarget

  /// The anchor of this item.
  @State private var anchor = ContextGaugeAnchor()

  @Environment(\.editorStyle) private var editorStyle

  // `Self.Content` names the content of the modifier: this file imports
  // FoundationModelsACP, whose `Content` type hides the associated type.
  func body(content: Self.Content) -> some View {
    content
      .contentShape(.capsule)
      .onTapGesture(perform: showContextUse)
      .accessibilityAction(.default, showContextUse)
      .popover(isPresented: popoverBinding, arrowEdge: .top) {
        popoverContent
      }
      .onAppear { target.contextUse.addAnchor(anchor) }
      .onDisappear { target.contextUse.removeAnchor(anchor) }
  }

  /// Whether the popover shows at this item. The body reads the state
  /// itself, so a change evaluates the body again; a read in a binding
  /// closure is not tracked.
  private var popoverBinding: Binding<Bool> {
    let presenter = target.contextUse
    let isShown = presenter.isPresented(at: anchor)
    return Binding(get: { isShown }, set: { presenter.popoverDidChange($0) })
  }

  /// The content of the popover, with the margin of the popover.
  private var popoverContent: some View {
    ContextUsagePopover(usage: session.usage).padding(editorStyle.spacing.l)
  }

  /// Runs ``AgentCommandVerb/showContextUse`` in the thread scope.
  private func showContextUse() {
    target.perform(.showContextUse)
  }
}

extension View {
  /// Sets the accessibility value of an item of the status bar.
  ///
  /// - Parameter text: The value, or `nil` to keep the item with no value.
  /// - Returns: The view with the value.
  @ViewBuilder fileprivate func statusBarItemValue(_ text: String?) -> some View {
    if let text {
      accessibilityValue(Text(verbatim: text))
    } else {
      self
    }
  }
}

extension View {
  /// Sets the hover text of an item of the status bar.
  ///
  /// - Parameter text: The text, or `nil` for no hover text.
  /// - Returns: The view with the text.
  @ViewBuilder fileprivate func statusBarItemHelp(_ text: String?) -> some View {
    if let text {
      help(Text(verbatim: text))
    } else {
      self
    }
  }
}

extension View {
  /// Gives an item of the status bar the height of the accessory row
  /// (``SwiftUI/View/composerRowItem()``): a circle of that side for a
  /// gauge, or that height with horizontal padding for text.
  ///
  /// - Parameters:
  ///   - isGauge: `true` for a part that shows only a gauge.
  ///   - padding: The horizontal padding of a text item.
  /// - Returns: The view in the shape of its item.
  @ViewBuilder fileprivate func statusBarItemShape(isGauge: Bool, padding inset: CGFloat) -> some View {
    if isGauge {
      frame(width: DefaultPromptAccessory.rowItemHeight).composerRowItem()
    } else {
      padding(.horizontal, inset).composerRowItem()
    }
  }
}
