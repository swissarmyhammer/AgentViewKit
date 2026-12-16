import AppKit
import EditorCommandsUI
import EditorStyle
import EditorSwiftUI
import EditorTheme
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The status line of a session: the header of the top bar of
/// ``AgentThreadView`` (D194).
///
/// The line shows the ``StatusLineDefinition`` of the environment
/// (``SwiftUI/View/statusLine(_:)``): by default the working folder, the git
/// branch and status, the languages of the code, and the session. It follows
/// the file and git changes of the folder and the end of each turn. The
/// text has the UI font and the colors of the theme (D143). The line draws
/// no button look (D193 (f)): a click on a module runs the host command of
/// the module (``SwiftUI/View/statusLineActions(_:)``). For a child session, the
/// session module shows the crumbs of the path to it, with their sibling
/// menus.
///
/// The view is one accessibility container with the plain text of the line
/// as its label, the full path of the working folder as its value, and the
/// identifier ``identifier``. Each module that takes a tap is a button
/// element in the container, also with no crumbs (^y43c2hw): it has the
/// identifier ``identifier(for:)``, its help as its value, and the frame of
/// its text, also when it is the one module of the line. The action of the
/// module is its Press command (`control.press`): a click, a press of
/// VoiceOver, the palette and the keys run the same host command. With crumbs,
/// each crumb is an element. The `directory` module shows the widest form of
/// its path that fits the width of the line, with whole names only, and the
/// full path of the working folder as its tooltip and its accessibility
/// value. When the folder is not watched for a reason that stays, a warning
/// sign shows after the folder and git modules (``StatusLineWatchSign``),
/// with the identifier ``StatusLineWatchSign/identifier``.
public struct StatusLineView: View {
  /// The accessibility identifier of the line.
  public static let identifier = "agent-status-line"

  /// The start of the accessibility identifier of each module.
  public static let moduleIdentifierPrefix = "agent-status-line-"

  /// The session.
  let session: SessionModel

  /// The connection, or `nil`: the `agent` module reads its name.
  let connection: ConnectionModel?

  /// The title of the session that the host gives, or `nil` for the title
  /// of the session model.
  let sessionTitle: String?

  /// Shows a session of the crumbs.
  let select: (SessionId) -> Void

  @Environment(\.statusLineDefinition) private var definition
  @Environment(\.statusLineHomeFolder) private var homeFolder
  @State private var model: StatusLineModel

  /// Makes the status line of a session.
  ///
  /// - Parameters:
  ///   - session: The session.
  ///   - connection: The connection, or `nil`.
  ///   - sessionTitle: The title of the session, or `nil` for the title of
  ///     the session model.
  ///   - model: The folder data, or `nil` for a model that reads the folder
  ///     with libgit2 and watches it with the watcher of the environment
  ///     (`.statusLineFolderWatcher(_:)`).
  ///   - select: Shows a session of the crumbs.
  public init(
    session: SessionModel, connection: ConnectionModel? = nil, sessionTitle: String? = nil,
    model: StatusLineModel? = nil, select: @escaping (SessionId) -> Void = { _ in }
  ) {
    self.session = session
    self.connection = connection
    self.sessionTitle = sessionTitle
    self.select = select
    _model = State(initialValue: Self.model(given: model))
  }

  /// The folder data of a line: the model of the host, or a model that the
  /// view makes for itself (``StatusLineModel/viewModel()``). The kit makes
  /// no watcher: a model of the view has no watcher until the environment
  /// gives one.
  ///
  /// - Parameter model: The model of the host, or `nil`.
  /// - Returns: The model of the line.
  static func model(given model: StatusLineModel?) -> StatusLineModel {
    model ?? StatusLineModel.viewModel()
  }

  /// The accessibility identifier of a module.
  ///
  /// - Parameter module: The module.
  /// - Returns: `agent-status-line-<module>`.
  public static func identifier(for module: StatusLineModuleID) -> String {
    moduleIdentifierPrefix + module.rawValue
  }

  public var body: some View {
    let path = session.path
    let showsCrumbs = path.count > 1 && definition.session.showsPath
    let input = StatusLineView.input(
      session: session, connection: connection, sessionTitle: sessionTitle, model: model, homeFolder: homeFolder)
    StatusLineContent(
      input: input, definition: definition, path: showsCrumbs ? path : [], rootTitle: sessionTitle, select: select
    )
    .followsStatusLineFolder(of: session, model: model, definition: definition)
  }

  /// The data of the line.
  static func input(
    session: SessionModel, connection: ConnectionModel?, sessionTitle: String?, model: StatusLineModel,
    homeFolder: URL? = nil
  ) -> StatusLineInput {
    let info = connection?.initializeResponse?.info
    let usage = session.usage
    let title = session.parent == nil ? (sessionTitle ?? session.displayTitle) : session.displayTitle
    var input = StatusLineInput(
      cwd: folder(of: session), displayNames: model.displayNames, git: model.git, files: model.files,
      sessionTitle: title,
      agentName: info?.displayName, agentVersion: info?.version,
      modelName: modelName(of: session.configOptions), contextUsed: usage?.used, contextSize: usage?.size,
      watchState: model.watchState)
    if let homeFolder {
      input.homeFolder = homeFolder.path(percentEncoded: false)
    }
    return input
  }

  /// The working folder of a session: its own `cwd`, or for a child session
  /// with no `cwd` the folder of the nearest session above it that has one.
  ///
  /// - Parameter session: The session.
  /// - Returns: The path, or `nil` when no session of the path has a `cwd`.
  static func folder(of session: SessionModel) -> String? {
    session.path.reversed().lazy.compactMap(\.cwd).first?.rawValue
  }

  /// The name of the current value of the model config option.
  static func modelName(of options: [SessionConfigOption]?) -> String? {
    guard let option = options?.first(where: { $0.category == .model }),
      case .select(let select) = option.type
    else { return nil }
    let choice = select.choices?.options.first { $0.value == select.currentValue }
    return choice?.name ?? select.currentValue.rawValue
  }
}

/// The rendered line.
///
/// The type has `package` access, so that the test support target measures
/// a part of the line in ``textStyle``. A host of the kit does not see it.
package struct StatusLineContent: View {
  let input: StatusLineInput
  let definition: StatusLineDefinition
  /// The path of crumbs, or empty for no crumbs.
  let path: [SessionModel]
  let rootTitle: String?
  let select: (SessionId) -> Void

  @Environment(\.statusLineActions) private var actions
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.themeSecondary) private var themeSecondary

  package var body: some View {
    StatusLineClock(definition: definition, date: input.date, content: line(at:))
  }

  private func line(at date: Date) -> some View {
    let rendering = StatusLineRenderer.render(definition, input: input, at: date)
    let sign = StatusLineWatchSign.sign(for: input.watchState)
    let signPosition = StatusLineWatchSign.position(in: rendering.pieces)
    return HStack(alignment: .firstTextBaseline, spacing: 0) {
      ForEach(Array(rendering.pieces.enumerated()), id: \.offset) { index, piece in
        if index == signPosition, let sign { signView(sign) }
        pieceView(piece)
      }
      if signPosition == rendering.pieces.count, let sign { signView(sign) }
    }
    .font(editorTheme.font(for: .ui, style: Self.textStyle))
    .lineLimit(1)
    .frame(maxWidth: .infinity, alignment: .leading)
    // The line is a container, so that each module that takes a tap is an
    // element of its own (^y43c2hw). VoiceOver reads the label and the value
    // of the container.
    .accessibilityElement(children: .contain)
    .accessibilityLabel(rendering.plainText)
    .statusLineAccessibilityValue(rendering.help(of: .directory))
    .accessibilityAddTraits(.isHeader)
    .accessibilityIdentifier(StatusLineView.identifier)
    // The full width of the line takes a click, so that a right click on
    // its empty part opens the context menu of the header (D193 (f)). The
    // shape is for clicks only, and it is after the element: an
    // accessibility shape on the line goes to the one module of a line with
    // one module, which then has the frame of the line (^y43c2hw).
    .contentShape(.interaction, Rectangle())
  }

  /// The text style of the line: the style of each run and of the crumbs.
  package static let textStyle = Font.TextStyle.callout

  /// The style of the crumbs in the line: the crumb text in the text style
  /// of the line.
  ///
  /// - Parameter style: The style of the environment.
  /// - Returns: The style with ``textStyle`` for the crumbs.
  static func lineCrumbStyle(_ style: EditorStyle) -> EditorStyle {
    var style = style
    style.buttons.crumbCaptionStyle = textStyle
    return style
  }

  /// Runs the host command of a module on the working folder: the action of
  /// the Press command of the module.
  ///
  /// - Parameter module: The module.
  private func run(_ module: StatusLineModuleID) {
    actions?(module, folder: input.cwd.map { AbsolutePath(rawValue: $0) })
  }

  /// The warning sign of a folder that is not watched: a symbol in the
  /// secondary color, with the help of the sign as its tooltip and its
  /// accessibility value.
  ///
  /// - Parameter sign: The sign.
  /// - Returns: The view of the sign.
  private func signView(_ sign: StatusLineWatchSign) -> some View {
    Text(Image(systemName: sign.symbolName))
      .foregroundStyle(themeSecondary)
      .padding(.leading, editorStyle.spacing.xs)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text(verbatim: sign.label))
      .statusLineHelp(sign.help)
      .accessibilityIdentifier(StatusLineWatchSign.identifier)
  }

  @ViewBuilder
  private func pieceView(_ piece: StatusLinePiece) -> some View {
    if piece.module == .session, !path.isEmpty {
      SessionBreadcrumb(path: path, rootTitle: rootTitle, select: select)
        // The crumbs take the text style of the line, not the bold headline
        // style of a crumb of EditorKit.
        .environment(\.editorStyle, Self.lineCrumbStyle(editorStyle))
        .accessibilityIdentifier(StatusLineView.identifier(for: .session))
    } else if let module = piece.module {
      // The module is a button with the frame of its text (^y43c2hw). Its
      // action is its Press command (`control.press`), so a click, a press
      // of VoiceOver, the palette and the keys of a focused module run the
      // host command (card ^r35tfdm). Its caption is the fixed name of the
      // module, so its scope path stays while its text changes, and each
      // module has a path of its own; the text is its label. The button
      // shows no system focus ring: the focus ring of its EditorKit scope is
      // its one focus look (Docs/decisions/focus-audit.md).
      PressButton(module.localizedName) {
        run(module)
      } label: {
        StatusLinePieceText(piece: piece)
          .contentShape(Rectangle())
          // The scope of the folder is in the label, so the scope path of
          // the button stays the same when the folder changes.
          .statusLineFolderScope(module == .directory ? piece.help : nil)
      }
      .buttonStyle(.plain)
      .withoutSystemFocusEffect()
      .statusLineHelp(piece.tooltip ?? piece.help, value: piece.help)
      .accessibilityIdentifier(StatusLineView.identifier(for: module))
    } else {
      StatusLineText(spans: piece.spans)
    }
  }
}

extension StatusLineModuleID {
  /// The localized name of the module, such as Git Branch: the caption of
  /// the button of the module, which the scope segment of the button holds
  /// and the palette title of its Press command names.
  ///
  /// The name is fixed, so the scope path of a module stays the same while
  /// its text changes, and two modules that show the same text have two
  /// paths (card ^r35tfdm).
  var localizedName: String {
    switch self {
    case .directory: String(localized: "Directory", bundle: .module)
    case .gitBranch: String(localized: "Git Branch", bundle: .module)
    case .gitStatus: String(localized: "Git Status", bundle: .module)
    case .gitState: String(localized: "Git State", bundle: .module)
    case .languages: String(localized: "Languages", bundle: .module)
    case .session: String(localized: "Session", bundle: .module)
    case .agent: String(localized: "Agent", bundle: .module)
    case .model: String(localized: "Model", bundle: .module)
    case .context: String(localized: "Context", bundle: .module)
    case .time: String(localized: "Time", bundle: .module)
    }
  }
}

extension View {
  /// Shows a text as the tooltip and as the accessibility value of a
  /// module.
  ///
  /// - Parameters:
  ///   - text: The help text of the module, or `nil` for none.
  ///   - value: The accessibility value when it is not `text`, or `nil`.
  /// - Returns: The view with the tooltip and the value.
  @ViewBuilder fileprivate func statusLineHelp(_ text: String?, value: String? = nil) -> some View {
    if let text {
      help(Text(verbatim: text)).statusLineAccessibilityValue(value ?? text)
    } else {
      self
    }
  }

  /// Sets the accessibility value of the line or of a module.
  ///
  /// - Parameter text: The value, or `nil` for no value.
  /// - Returns: The view with the value.
  @ViewBuilder fileprivate func statusLineAccessibilityValue(_ text: String?) -> some View {
    if let text {
      accessibilityValue(Text(verbatim: text))
    } else {
      self
    }
  }
}

/// The runs of one part of the line in the widest form that fits the width
/// that the line gives to the part.
///
/// The view uses no `ViewThatFits`, which measures each form again in each
/// layout pass (^2n9ymsh). ``StatusLineFormLayout`` measures each form one
/// time for each change of the forms, and gives the part the size of the
/// widest form that fits. The view reads the width of each form and the
/// width of the part with `onGeometryChange(for:of:action:)`, and shows only
/// the form that fits. The other forms are hidden, and VoiceOver does not
/// read them.
///
/// The view has `package` access, so that the test support target measures
/// the text of a part as the line draws it. A host of the kit does not see
/// it.
package struct StatusLinePieceText: View {
  /// The part of the line.
  let piece: StatusLinePiece

  /// The measured width of each form, by its index in ``forms``.
  @State private var formWidths: [Int: CGFloat] = [:]

  /// The measured width of the part. Before the first layout, the width
  /// has no limit, so the part shows its widest form.
  @State private var width: CGFloat = .infinity

  /// The forms of the runs, from the widest.
  private var forms: [[StatusLineSpan]] {
    [piece.spans] + piece.narrowerSpans
  }

  /// Whether the part ends with the folder symbol alone: the `directory`
  /// module, when not even its last folder fits (card ^wjspssv). The path
  /// chip of the kit does the same: with no room for the name, the symbol
  /// stays, and the whole path is the tooltip and the accessibility value.
  private var endsWithFolderSymbol: Bool {
    piece.module == .directory
  }

  /// Makes the view of a part.
  ///
  /// - Parameter piece: The part of the line.
  package init(piece: StatusLinePiece) {
    self.piece = piece
  }

  package var body: some View {
    let forms = forms
    let count = forms.count + (endsWithFolderSymbol ? 1 : 0)
    if count == 1 {
      StatusLineText(spans: piece.spans)
    } else {
      let shown = StatusLineFormLayout.indexOfWidestForm(
        fitting: width, in: (0..<count).map { formWidths[$0] ?? .infinity })
      StatusLineFormLayout {
        ForEach(0..<count, id: \.self) { index in
          form(at: index, of: forms)
            .opacity(index == shown ? 1 : 0)
            .accessibilityHidden(index != shown)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { formWidths[index] = $0 }
        }
      }
      .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }
  }

  /// One form of the part: the runs of a text form, or the folder symbol
  /// after the last of them.
  ///
  /// - Parameters:
  ///   - index: The index of the form.
  ///   - forms: The forms of the runs.
  /// - Returns: The view of the form.
  @ViewBuilder
  private func form(at index: Int, of forms: [[StatusLineSpan]]) -> some View {
    if index < forms.count {
      StatusLineText(spans: forms[index])
    } else {
      EditorSymbolImage(.file(.folder))
    }
  }
}

/// The layout of the forms of one part of the status line, from the widest:
/// the part takes the size of the widest form that fits the proposed width,
/// as a `ViewThatFits` in the horizontal axis does.
///
/// The layout measures the ideal width of each form one time, in its cache,
/// and measures again only when the forms change. It puts the form that fits
/// in the proposed size, and each other form at its ideal size, so that the
/// view can read the width of each form. When no form fits, the part shows
/// the narrowest form, which the line then truncates.
struct StatusLineFormLayout: Layout {
  /// The ideal width of each form.
  struct Cache {
    /// The ideal width of each form, from the widest form.
    let widths: [CGFloat]
  }

  /// The index of the widest form that fits a width.
  ///
  /// - Parameters:
  ///   - width: The width, or `nil` for the ideal size.
  ///   - widths: The width of each form, from the widest form.
  /// - Returns: The index of the first form that is not wider than `width`,
  ///   the first index for no width, and the last index when no form fits.
  static func indexOfWidestForm(fitting width: CGFloat?, in widths: [CGFloat]) -> Int {
    guard let width else { return 0 }
    return widths.firstIndex { $0 <= width } ?? max(widths.count - 1, 0)
  }

  /// Measures the ideal width of each form.
  ///
  /// - Parameter subviews: The forms, from the widest.
  /// - Returns: The cache with the width of each form.
  func makeCache(subviews: Subviews) -> Cache {
    Cache(widths: subviews.map { $0.sizeThatFits(.unspecified).width })
  }

  /// The size of the widest form that fits the proposal.
  ///
  /// - Parameters:
  ///   - proposal: The size that the parent proposes.
  ///   - subviews: The forms, from the widest.
  ///   - cache: The width of each form.
  /// - Returns: The size of the form in the proposal, or zero with no form.
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
    guard !subviews.isEmpty else { return .zero }
    return subviews[Self.indexOfWidestForm(fitting: proposal.width, in: cache.widths)].sizeThatFits(proposal)
  }

  /// Puts the form that fits in `bounds`, and each other form at its ideal
  /// size at the same origin.
  ///
  /// - Parameters:
  ///   - bounds: The bounds of the part.
  ///   - proposal: The size that the parent proposes.
  ///   - subviews: The forms, from the widest.
  ///   - cache: The width of each form.
  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
    let shown = Self.indexOfWidestForm(fitting: bounds.width, in: cache.widths)
    for (index, subview) in subviews.enumerated() {
      subview.place(
        at: bounds.origin, anchor: .topLeading,
        proposal: index == shown ? ProposedViewSize(bounds.size) : .unspecified)
    }
  }

  /// The vertical guide of the form that fits, such as its first text
  /// baseline, so that the line aligns the part on the shown form.
  ///
  /// - Parameters:
  ///   - guide: The guide.
  ///   - bounds: The bounds of the part.
  ///   - proposal: The size that the parent proposes.
  ///   - subviews: The forms, from the widest.
  ///   - cache: The width of each form.
  /// - Returns: The position of the guide of the shown form, or `nil` with
  ///   no form.
  func explicitAlignment(
    of guide: VerticalAlignment, in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews,
    cache: inout Cache
  ) -> CGFloat? {
    guard !subviews.isEmpty else { return nil }
    let shown = subviews[Self.indexOfWidestForm(fitting: bounds.width, in: cache.widths)]
    return bounds.minY + shown.dimensions(in: ProposedViewSize(bounds.size))[guide]
  }
}

/// The input of the text of a ``StatusLineText``: the runs, and the colors
/// and the icon size that the environment gives to them.
nonisolated struct StatusLineTextInput: Equatable {
  /// The runs.
  let spans: [StatusLineSpan]

  /// The color of each run, with the dimmed opacity.
  let colors: [Color]

  /// The side of a bundled icon, in points.
  let iconSide: CGFloat
}

/// The parts of the text of a ``StatusLineText``, in order: each sequence
/// of text runs joins into one `AttributedString`, and each image is a part
/// of its own.
private struct StatusLineTextParts {
  /// The parts before the pending text.
  private var parts: [Text] = []

  /// The text runs after the last image.
  private var pending = AttributedString()

  /// Adds a text run to the pending text.
  ///
  /// - Parameter run: The styled run.
  mutating func append(_ run: AttributedString) {
    pending.append(run)
  }

  /// Adds the pending text as a part, and then an image.
  ///
  /// - Parameter image: The styled text of the image.
  mutating func append(_ image: Text) {
    flushPending()
    parts.append(image)
  }

  /// The parts, with the pending text as the last part.
  ///
  /// - Returns: The parts, or one empty text when no run has text.
  mutating func finished() -> [Text] {
    flushPending()
    return parts.isEmpty ? [Text(AttributedString())] : parts
  }

  /// Adds the pending text as a part when it is not empty.
  private mutating func flushPending() {
    guard !pending.characters.isEmpty else { return }
    parts.append(Text(pending))
    pending = AttributedString()
  }
}

/// The runs of one part of the line, as one text.
///
/// The view builds its text one time for each set of runs and colors
/// (``ParseMemo``), and not in each evaluation of its body (^2n9ymsh). Each
/// sequence of text runs is one `AttributedString`, so SwiftUI does not scan
/// a nested localized key in each layout pass. A set of runs with no image
/// is one `Text` of one `AttributedString`. An `AttributedString` holds no
/// image, so a set of runs with an SF Symbol or an icon is one `Text` that
/// puts its text parts and its images side by side, at one level.
///
/// In a debug build, each build adds one count to the
/// ``BodyEvaluationCounter`` key ``counterKey(for:)``.
struct StatusLineText: View {
  let spans: [StatusLineSpan]

  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.themeForeground) private var themeForeground
  @Environment(\.themeSecondary) private var themeSecondary
  @Environment(\.themeAccent) private var themeAccent

  /// The last text that the view built, with its input.
  @State private var memo = ParseMemo<StatusLineTextInput, Text>()

  /// The start of the ``BodyEvaluationCounter`` key of each text build.
  static let counterKeyPrefix = "status-line-text-"

  /// The ``BodyEvaluationCounter`` key of the text builds of a set of runs.
  ///
  /// - Parameter spans: The runs.
  /// - Returns: ``counterKeyPrefix`` and the plain text of the runs.
  static func counterKey(for spans: [StatusLineSpan]) -> String {
    counterKeyPrefix + spans.map(\.plainText).joined()
  }

  var body: some View {
    if spans.contains(where: \.isGauge) {
      gaugeRow
    } else {
      let input = StatusLineTextInput(
        spans: spans, colors: spans.map { styleColor(of: $0.style) },
        iconSide: StatusLineIcons.side(forPointSize: Self.pointSize))
      memo.value(for: input, counterKey: Self.counterKey(for: spans), parse: Self.text(of:))
    }
  }

  /// The runs of a part with a gauge, side by side: each sequence of the
  /// other runs is one text, and each gauge is a ``StatusLineGauge``. A
  /// `Text` holds no SwiftUI `Gauge`.
  private var gaugeRow: some View {
    HStack(alignment: .firstTextBaseline, spacing: 0) {
      ForEach(Array(StatusLineGaugeSegment.segments(of: spans).enumerated()), id: \.offset) { _, segment in
        switch segment {
        case .text(let runs):
          StatusLineText(spans: runs)
        case .gauge(let fraction, let percentage, let style):
          StatusLineGauge(
            fraction: fraction, percentage: percentage,
            accessibilityValue: StatusLineSpan.gaugeAccessibilityValue(percentage: percentage),
            color: styleColor(of: style))
        }
      }
    }
  }

  /// The text of a set of runs.
  ///
  /// - Parameter input: The runs, with their colors.
  /// - Returns: One `Text` of one `AttributedString` when the runs have no
  ///   image. Otherwise one `Text` with the parts side by side.
  static func text(of input: StatusLineTextInput) -> Text {
    let parts = parts(of: input)
    if parts.count == 1, let part = parts.first {
      return part
    }
    var interpolation = LocalizedStringKey.StringInterpolation(literalCapacity: 0, interpolationCount: parts.count)
    for part in parts {
      interpolation.appendInterpolation(part)
    }
    return Text(LocalizedStringKey(stringInterpolation: interpolation))
  }

  /// The parts of the text of a set of runs: one `Text` of one
  /// `AttributedString` for each sequence of text runs, and one `Text` for
  /// each image.
  ///
  /// - Parameter input: The runs, with their colors.
  /// - Returns: The parts, in order. Runs with no text give one empty part.
  private static func parts(of input: StatusLineTextInput) -> [Text] {
    var parts = StatusLineTextParts()
    for (span, color) in zip(input.spans, input.colors) {
      switch span.content {
      case .text(let value):
        parts.append(attributedRun(value, style: span.style, color: color))
      case .sfSymbol(let name):
        parts.append(styledImage(Text(Image(systemName: name)), style: span.style, color: color))
      case .icon(let name):
        parts.append(styledImage(iconText(named: name, side: input.iconSide), style: span.style, color: color))
      case .gauge:
        // The gauge row draws each gauge (``StatusLineGaugeSegment``), so a
        // text has no gauge run.
        break
      }
    }
    return parts.finished()
  }

  /// The styled text of a text run.
  ///
  /// - Parameters:
  ///   - value: The text of the run.
  ///   - style: The style of the run.
  ///   - color: The color of the run.
  /// - Returns: The text, bold and italic as the style asks.
  private static func attributedRun(_ value: String, style: StatusLineStyle, color: Color) -> AttributedString {
    var run = AttributedString(value)
    run.swiftUI.foregroundColor = color
    var intent: InlinePresentationIntent = []
    if style.modifiers.contains(.bold) { intent.insert(.stronglyEmphasized) }
    if style.modifiers.contains(.italic) { intent.insert(.emphasized) }
    if !intent.isEmpty { run.inlinePresentationIntent = intent }
    return run
  }

  /// The text of a bundled icon. An icon that the kit does not bundle shows
  /// its name.
  ///
  /// - Parameters:
  ///   - name: The name of the icon, such as `swift`.
  ///   - side: The side of the icon, in points.
  /// - Returns: The text of the icon.
  private static func iconText(named name: String, side: CGFloat) -> Text {
    guard let image = StatusLineIcons.image(named: name, side: side) else { return Text(verbatim: name) }
    return Text(Image(nsImage: image).renderingMode(.template)).baselineOffset(Self.iconBaselineOffset)
  }

  /// The text of an image run in the style of the run.
  ///
  /// - Parameters:
  ///   - text: The text of the image.
  ///   - style: The style of the run.
  ///   - color: The color of the run.
  /// - Returns: The text, bold and italic as the style asks, in the color.
  private static func styledImage(_ text: Text, style: StatusLineStyle, color: Color) -> Text {
    var text = text
    if style.modifiers.contains(.bold) { text = text.bold() }
    if style.modifiers.contains(.italic) { text = text.italic() }
    return text.foregroundStyle(color)
  }

  /// The color of a run, with the dimmed opacity for a dimmed run.
  ///
  /// - Parameter style: The style of the run.
  /// - Returns: The color.
  private func styleColor(of style: StatusLineStyle) -> Color {
    let color = color(of: style.color)
    return style.modifiers.contains(.dimmed) ? color.opacity(Self.dimmedOpacity) : color
  }

  /// The point size of the text of the line: the callout size of the
  /// system, as the UI font of the theme in the callout style.
  static var pointSize: CGFloat { NSFont.preferredFont(forTextStyle: .callout).pointSize }

  /// The height of the capital letters of the font of the line.
  static var capHeight: CGFloat { NSFont.preferredFont(forTextStyle: .callout).capHeight }

  /// The move of an icon below the baseline, so that it centers on the
  /// letters as an SF Symbol does.
  nonisolated static let iconBaselineOffset: CGFloat = -2

  /// The opacity of a dimmed run.
  static let dimmedOpacity = 0.6

  /// The color of a style color: an entry of the terminal palette of the
  /// theme, or a role of the theme.
  private func color(of color: StatusLineStyle.Color?) -> Color {
    switch color {
    case nil, .role(.primary): themeForeground
    case .role(.secondary): themeSecondary
    case .role(.tertiary): themeSecondary.opacity(Self.dimmedOpacity)
    case .role(.accent): themeAccent
    case .ansi(let ansi): editorTheme.terminalPalette[Self.paletteEntry(ansi)]
    }
  }

  /// The terminal palette entry of an ANSI color name.
  static func paletteEntry(_ color: StatusLineStyle.ANSIColor) -> TerminalPalette.Entry {
    switch color {
    case .black: .black
    case .red: .red
    case .green: .green
    case .yellow: .yellow
    case .blue: .blue
    case .purple, .magenta: .magenta
    case .cyan: .cyan
    case .white: .white
    case .brightBlack: .brightBlack
    case .brightRed: .brightRed
    case .brightGreen: .brightGreen
    case .brightYellow: .brightYellow
    case .brightBlue: .brightBlue
    case .brightPurple, .brightMagenta: .brightMagenta
    case .brightCyan: .brightCyan
    case .brightWhite: .brightWhite
    }
  }
}

extension StatusLineSpan {
  /// `true` when the run is a gauge.
  var isGauge: Bool {
    if case .gauge = content { true } else { false }
  }
}

/// One part of a set of runs with a gauge: a sequence of the other runs,
/// which is one text, or one gauge.
enum StatusLineGaugeSegment: Equatable {
  /// A sequence of runs with no gauge.
  case text([StatusLineSpan])
  /// A gauge, with its fraction, its percentage and its style.
  case gauge(fraction: Double, percentage: Int?, style: StatusLineStyle)

  /// The parts of a set of runs, in order.
  ///
  /// - Parameter spans: The runs.
  /// - Returns: Each gauge as a part of its own, and each sequence of the
  ///   other runs between the gauges as one part.
  static func segments(of spans: [StatusLineSpan]) -> [StatusLineGaugeSegment] {
    spans.reduce(into: []) { segments, span in
      if case .gauge(let fraction, let percentage) = span.content {
        segments.append(.gauge(fraction: fraction, percentage: percentage, style: span.style))
      } else if case .text(let runs) = segments.last {
        segments[segments.count - 1] = .text(runs + [span])
      } else {
        segments.append(.text([span]))
      }
    }
  }
}

/// The context gauge of the status line and of the status bar: a SwiftUI
/// `Gauge` with the circular style, an open arc with a marker at the value
/// (the user, 2026-12-02).
///
/// The arc is a gradient of the theme color of the gauge run, the color of
/// the style of the run (``arcStops(of:scheme:)``). The two stops have a
/// contrast of 3:1 or more against the background of the color scheme
/// (WCAG 1.4.11): the start is the form of the color nearest to the
/// background, and the end is the color, held to 3:1. When the end is
/// nearer to the start than one ramp step (``arcStepContrast``), the end
/// moves to one ramp step from the start, away from the background. The arc
/// has no fixed green, yellow and red scale (the user, 2026-12-08: "let's
/// use the theme color gradient and not r y g").
///
/// The circular style of macOS has a fixed size (``styleSide``), and a
/// smaller frame or control size does not make it smaller. The view scales
/// it down. In the status line it has the side of an icon of the line
/// (``StatusLineIcons/side(forPointSize:)``). In the status bar
/// (``SwiftUI/EnvironmentValues/statusLineGaugeSide``) it has the larger
/// ``barSide``. The gauge draws no text: a percentage beside it is a text
/// run of the format, such as `$percentage`.
struct StatusLineGauge: View {
  /// One color stop of the arc.
  struct ArcStop: Hashable {
    /// The color of the stop.
    let color: Color.Resolved
    /// The location of the stop on the arc, from 0 to 1.
    let location: Double
  }

  /// The used part of the context window, from 0 to 1.
  let fraction: Double

  /// The used percentage of the context window, from 0 to 100, or `nil`
  /// before the first `usage` update.
  let percentage: Int?

  /// The accessibility value, such as "42% of context used".
  let accessibilityValue: String

  /// The theme color of the gauge run: the color of its style, with the
  /// dimmed opacity for a dimmed style. The arc is a gradient of this color
  /// (``arcStops(of:scheme:)``).
  let color: Color

  /// The side of a `Gauge` with the `accessoryCircular` style on macOS, in
  /// points.
  static let styleSide: CGFloat = 58

  /// The side of the gauge in the status bar, in points. It is larger than
  /// an icon of the line, so that the open end and the marker of the arc are
  /// clear in the round item of the `minimal` bar, where the gauge is the
  /// whole content. It leaves 2 points above and below in the row
  /// (``DefaultPromptAccessory/rowItemHeight``), so it does not touch the
  /// edge of its glass. The two bar presets have the same side, so the text
  /// does not change the size of the gauge.
  static let barSide: CGFloat = 18

  /// The smallest WCAG contrast ratio between the start and the end of the
  /// arc: one ramp step, the contrast of two neighbor steps of the ramp of
  /// the context use popover (``ContextUsageRamp/neighborContrast``), so
  /// the start and the end are two different forms.
  static let arcStepContrast = ContextUsageRamp.neighborContrast

  /// The color stops of the arc of a gauge.
  ///
  /// The two stops have the hue of the color and a WCAG relative luminance
  /// in ``ContextUsageRamp/luminanceRange(of:)``: each luminance in that
  /// range has a contrast of 3:1 or more, with a margin, against the
  /// background of the scheme (WCAG 1.4.11). The background is the header
  /// glass and the composer capsule glass, which the background luminances
  /// of ``ContextUsageRamp`` limit. The method is the method of the donut of
  /// the context use popover (``ContextUsageRamp/color(of:luminance:)``).
  ///
  /// - The end is the color, with its luminance held in the range. A light
  ///   color in the light scheme, such as a yellow, gets darker, and a dark
  ///   color in the dark scheme, such as a navy, gets lighter.
  /// - The start is the edge of the range nearest to the background: the
  ///   lightest luminance in the light scheme, and the darkest in the dark
  ///   scheme. When the end is nearer to the start than one ramp step
  ///   (``arcStepContrast``), the end moves to one ramp step from the start,
  ///   away from the background. Thus the start is always nearer to the
  ///   background than the end, and the arc goes from the weak form to the
  ///   strong form.
  /// - The two stops have the opacity of the color. The 3:1 is for the
  ///   color before its opacity: a dimmed style or the `tertiary` role
  ///   lowers the contrast of the two stops alike, as it lowers the
  ///   contrast of a dimmed text run.
  ///
  /// The thresholds of the `context` module do not change the arc.
  ///
  /// - Parameters:
  ///   - color: The theme color of the gauge run, resolved in the
  ///     environment of the gauge.
  ///   - scheme: The color scheme of the gauge.
  /// - Returns: Two stops: the start form at 0, and the end form at 1.
  static func arcStops(of color: Color.Resolved, scheme: ColorScheme) -> [ArcStop] {
    let range = ContextUsageRamp.luminanceRange(of: scheme)
    let flare = ContextUsageRamp.flare
    let luminance = ContextUsageRamp.luminance(of: color)
    let start = scheme == .dark ? range.lowerBound : range.upperBound
    // The luminance of the end one ramp step from the start, away from the
    // background.
    let stepped =
      scheme == .dark ? (start + flare) * arcStepContrast - flare : (start + flare) / arcStepContrast - flare
    let end =
      scheme == .dark
      ? max(min(luminance, range.upperBound), stepped) : min(max(luminance, range.lowerBound), stepped)
    let endColor = end == luminance ? color : form(of: color, luminance: end)
    return [
      ArcStop(color: form(of: color, luminance: start), location: 0),
      ArcStop(color: endColor, location: 1),
    ]
  }

  /// A form of a color with another luminance, the same hue and the same
  /// opacity.
  ///
  /// - Parameters:
  ///   - color: The color.
  ///   - luminance: The aim WCAG relative luminance.
  /// - Returns: The form.
  private static func form(of color: Color.Resolved, luminance: Double) -> Color.Resolved {
    var form = ContextUsageRamp.color(of: color, luminance: luminance)
    form.opacity = color.opacity
    return form
  }

  @Environment(\.self) private var environment
  @Environment(\.statusLineGaugeSide) private var givenSide

  var body: some View {
    let side = givenSide ?? StatusLineIcons.side(forPointSize: StatusLineText.pointSize)
    let capHeight = StatusLineText.capHeight
    Gauge(value: fraction) { EmptyView() }
      .gaugeStyle(.accessoryCircular)
      .tint(arc)
      .scaleEffect(side / Self.styleSide)
      .frame(width: side, height: side)
      // The center of the gauge is at the center of the capital letters of
      // the line, at each side of the gauge.
      .alignmentGuide(.firstTextBaseline) { ($0.height + capHeight) / 2 }
      // The gauge gives its use as text, and not its raw fraction.
      .accessibilityElement(children: .ignore)
      .accessibilityValue(Text(verbatim: accessibilityValue))
  }

  /// The gradient of the arc (``arcStops(of:scheme:)``).
  private var arc: Gradient {
    let stops = Self.arcStops(of: color.resolve(in: environment), scheme: environment.colorScheme)
    return Gradient(stops: stops.map { .init(color: Color($0.color), location: $0.location) })
  }
}

extension View {
  /// Puts the `directory` module in the scope of its folder: the context menu
  /// and the commands of the folder, Open, Reveal in Finder and Copy Path, as
  /// a path chip of the kit has them (card ^wjspssv). The module keeps its
  /// own press and its own focus ring, so the scope draws none of its own.
  ///
  /// - Parameter folder: The absolute path of the folder, or `nil` for a
  ///   module that is not the directory.
  /// - Returns: The view in the scope of the folder, or this view.
  @ViewBuilder fileprivate func statusLineFolderScope(_ folder: String?) -> some View {
    if let folder {
      agentAttachmentScope(
        Attachment(url: URL(filePath: folder, directoryHint: .isDirectory)), focusLook: .contentSurface)
    } else {
      self
    }
  }
}
