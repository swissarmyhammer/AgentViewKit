import EditorCommands
import EditorStyle
import EditorSwiftUI
import SwiftUI

/// The bar of one status message: a title line, and an explanation below it.
///
/// The title line holds the symbol, the title, and at the end of the line, one
/// optional button with a symbol and a text, and then an optional Dismiss
/// button (``init(message:action:dismiss:identifier:)``). The symbol and the
/// buttons are centered on the title. The explanation stands below that line,
/// under the title and not under the symbol, and wraps at the width of the
/// bar, so its length never moves the symbol or the buttons down the bar. With no
/// explanation, the bar is only its title line (``StatusTitleLayout``).
///
/// Each message has a title, a few words that stand alone on the title line.
/// A longer text is the explanation.
///
/// The surface of the bar comes from the ``StatusBarPlacement`` of the
/// environment (``SwiftUI/View/statusBarPlacement(_:)``, TestudoApp D213):
///
/// - In content, the default, the bar has no fill and no glass. A separator
///   stroke marks its edge (`.inlineEdge(radius:)`, D113).
/// - A note that floats over content is on the floating glass of the kit
///   (`.floatingGlass()` of EditorStyle), the glass of the status line, so
///   the text under the note does not show through it. The glass has no
///   separator stroke. Under Reduce Transparency, the system gives the glass
///   an opaque background. The button of the bar stands on that glass
///   (`.editorButtonSurface(.glass)`), so it takes the bordered style, and no
///   glass stands on glass.
///
/// Its buttons take their look from the ``StatusBarActionStyle`` of the
/// environment: by default ``GlassStatusBarActionStyle``, the button of the
/// action in the style of its surface: the `.glass` style of a button that
/// the content scrolls under, and the bordered style on the glass of a
/// floating note (EditorKit `style.md`, rule 4). A kit that gives the button
/// more, such as the focus scope of a bar control, sets its own style with
/// ``SwiftUI/View/statusBarActionStyle(_:)``.
///
/// The text of the bar has the ``Message/identifier`` of its message. It is one
/// accessibility element, the title, with the label of the title and the
/// explanation. The accessibility label of the bar is the title.
///
/// A bar is dismissible when its action is
/// ``Action/makeDismiss(identifier:perform:)``, as the bar of a notice is. Its
/// button shows only its symbol, and its title is the tooltip and the
/// accessibility label. A bar that has a button of the host and is also
/// dismissible, such as a refusal with an Open Models Settings button, gives
/// the button of the host as its `action` and the Dismiss button as its
/// `dismiss`. The Dismiss button then stands after the button of the host, in
/// the same style, and VoiceOver reads it after that button. Each button has
/// its own identifier, which must not be the identifier of the other button,
/// and runs its own closure. The bar has no
/// key of its own, such as Esc, for its buttons: a host that removes the bar
/// with a key gives that key itself.
///
/// In a narrow bar, the title wraps and is never cut, and the two buttons stay
/// on the title line: a button with no room for its caption shows only its
/// symbol, and its title stays its tooltip and its accessibility label. The
/// bar has no outer padding: the layout that holds it gives the space around
/// it (`style.md`, rule 10).
///
/// The symbol is an EditorKit `EditorSymbolImage` in the tone of the
/// ``Message/severity`` of the message (``Message/Severity/tone``): the
/// error, warning or information color of the EditorKit theme (D112), or the
/// secondary style of its place for a neutral message. No symbol uses the
/// accent of the theme: the accent is only for the selection and the focus
/// (card ^y2mrfxt).
///
/// The symbol of a message of work that goes on (``Message/isOngoing``)
/// shows EditorKit's live symbol effect (`liveSymbolEffect(isActive:)` of
/// `EditorSwiftUI`). Under Reduce Motion, the symbol does not move.
public struct StatusBar: View {
  /// The text that a bar shows.
  public struct Message: Equatable, Sendable {
    /// How much a message asks of the user, which gives the color of its
    /// symbol.
    public enum Severity: Equatable, Sendable {
      /// A message of a state with no concern, such as an agent that runs or
      /// a closed session. Its symbol has the `.secondary` style.
      case neutral

      /// A message that informs. Its symbol has the information color of
      /// the theme.
      case information

      /// A message of a state that needs care, such as missed updates. Its
      /// symbol has the warning color of the theme.
      case warning

      /// A message of a failure, such as a failed turn or a failed
      /// connection. Its symbol has the error color of the theme.
      case failure

      /// The EditorKit tone the symbol of a message of this severity draws
      /// in: `EditorSymbol.Tone.neutral` for a neutral message, which
      /// draws in the secondary style of its place, and the information,
      /// warning or error token of the theme for each other severity.
      public var tone: EditorSymbol.Tone {
        switch self {
        case .neutral: .neutral
        case .information: .information
        case .warning: .warning
        case .failure: .error
        }
      }
    }

    /// The short title of the bar.
    public let title: String

    /// The explanation below the title. An empty explanation shows no line.
    public let explanation: String

    /// The SF Symbol name of the bar.
    public let symbolName: String

    /// The accessibility identifier of the text of the bar. Each message has
    /// a different identifier.
    public let identifier: String

    /// How much the message asks of the user.
    public let severity: Severity

    /// Whether the message tells of work that goes on, such as an agent that
    /// runs or a replay of the history. The bar animates the symbol of such
    /// a message with a symbol effect, except under Reduce Motion.
    public let isOngoing: Bool

    /// The accessibility label of the text of the bar, or `nil` for the title
    /// and the explanation.
    public let accessibilityLabel: String?

    /// The help tag of the symbol, or `nil` for no help tag.
    public let symbolHelp: String?

    /// Makes the text of a bar.
    ///
    /// - Parameters:
    ///   - title: The short title of the bar.
    ///   - explanation: The explanation below the title. An empty explanation
    ///     shows no line.
    ///   - symbolName: The SF Symbol name of the bar. Read it from
    ///     EditorKit's `EditorSymbol`, or from `ItemStatus` of EditorStyle.
    ///   - identifier: The accessibility identifier of the text of the bar.
    ///   - severity: How much the message asks of the user. The default is
    ///     ``Severity/neutral``.
    ///   - isOngoing: Whether the message tells of work that goes on. The
    ///     default is `false`.
    ///   - accessibilityLabel: The accessibility label of the text of the bar,
    ///     or `nil` for the title and the explanation.
    ///   - symbolHelp: The help tag of the symbol, or `nil` for no help tag.
    public init(
      title: String, explanation: String, symbolName: String, identifier: String, severity: Severity = .neutral,
      isOngoing: Bool = false, accessibilityLabel: String? = nil, symbolHelp: String? = nil
    ) {
      self.title = title
      self.explanation = explanation
      self.symbolName = symbolName
      self.identifier = identifier
      self.severity = severity
      self.isOngoing = isOngoing
      self.accessibilityLabel = accessibilityLabel
      self.symbolHelp = symbolHelp
    }

    /// The accessibility label of the text of the bar: ``accessibilityLabel``,
    /// or the ``StatusTitleText/label(title:explanation:)`` of the title and
    /// the explanation.
    var textLabel: String {
      accessibilityLabel ?? StatusTitleText.label(title: title, explanation: explanation)
    }
  }

  /// The button of a bar.
  ///
  /// An action has one of two forms. The closure form
  /// (``init(title:systemImage:identifier:isEnabled:hint:isIconOnly:perform:)``)
  /// holds its own title, symbol, availability and closure. The command form
  /// (``init(command:identifier:hint:isIconOnly:)``) names a registered
  /// command and holds none of these: the bar draws it as an EditorKit
  /// `EditorButton(command:look:)`, which reads the title, the symbol, the
  /// availability and the reason from the command and runs the command on a
  /// press. Every behavior is a named command, and a button runs it.
  public struct Action {
    /// What a press does: runs a closure, or runs a registered command. Each
    /// form holds only what it needs.
    enum Form {
      /// The button holds its own title, symbol and closure.
      case closure(title: String, systemImage: String, perform: @MainActor () -> Void)

      /// The button names a command and reads the rest from the registry.
      case command(CommandID)
    }

    /// What a press does.
    let form: Form

    /// The text of the button, or `nil` for the command form, whose text is
    /// the title of its command.
    public var title: String? {
      guard case .closure(let title, _, _) = form else { return nil }
      return title
    }

    /// The SF Symbol name that the button shows before its text, or `nil`
    /// for the command form, whose symbol is the icon of its command. Read it
    /// from EditorKit's `EditorSymbol`.
    public var systemImage: String? {
      guard case .closure(_, let systemImage, _) = form else { return nil }
      return systemImage
    }

    /// The id of the command that the button runs, or `nil` for the closure
    /// form.
    public var command: CommandID? {
      guard case .command(let command) = form else { return nil }
      return command
    }

    /// The closure that a press calls, or `nil` for the command form, where a
    /// press runs the command.
    public var perform: (@MainActor () -> Void)? {
      guard case .closure(_, _, let perform) = form else { return nil }
      return perform
    }

    /// The accessibility identifier of the button.
    public let identifier: String

    /// Whether the button takes a press. It is always `true` for the command
    /// form: the availability of the command decides there.
    public let isEnabled: Bool

    /// The accessibility hint of the button, or `nil` for no hint.
    public let hint: String?

    /// Whether the button shows only its symbol. Its title is then the
    /// accessibility label.
    public let isIconOnly: Bool

    /// Makes the button of a bar that runs a closure.
    ///
    /// - Parameters:
    ///   - title: The text of the button.
    ///   - systemImage: The SF Symbol name that the button shows before its
    ///     text.
    ///   - identifier: The accessibility identifier of the button.
    ///   - isEnabled: Whether the button takes a press.
    ///   - hint: The accessibility hint of the button, or `nil` for no hint.
    ///   - isIconOnly: Whether the button shows only its symbol. The default
    ///     is `false`.
    ///   - perform: The closure that a press calls.
    public init(
      title: String, systemImage: String, identifier: String, isEnabled: Bool, hint: String? = nil,
      isIconOnly: Bool = false, perform: @escaping @MainActor () -> Void
    ) {
      self.form = .closure(title: title, systemImage: systemImage, perform: perform)
      self.identifier = identifier
      self.isEnabled = isEnabled
      self.hint = hint
      self.isIconOnly = isIconOnly
    }

    /// Makes the button of a bar that runs a registered command.
    ///
    /// The bar draws the button as `EditorButton(command:look:)` in the action
    /// look. The title, the symbol, the availability and the reason come from
    /// the command at the scope of the bar, so the button follows the registry
    /// as it changes, and a command with no visible row there shows no button.
    /// A press runs the command at that scope. The button sets no tooltip of
    /// its own.
    ///
    /// - Parameters:
    ///   - command: The id of the command.
    ///   - identifier: The accessibility identifier of the button.
    ///   - hint: The accessibility hint of the button, or `nil` for no hint.
    ///   - isIconOnly: Whether the button shows only its symbol. The default
    ///     is `false`.
    public init(command: CommandID, identifier: String, hint: String? = nil, isIconOnly: Bool = false) {
      self.form = .command(command)
      self.identifier = identifier
      self.isEnabled = true
      self.hint = hint
      self.isIconOnly = isIconOnly
    }

    /// Makes the Dismiss button of a dismissible bar, such as the bar of a
    /// notice.
    ///
    /// - Parameters:
    ///   - identifier: The accessibility identifier of the button.
    ///   - perform: The closure that a press calls: it removes the bar.
    /// - Returns: The button, which shows only the `EditorSymbol.action(.dismiss)`
    ///   symbol.
    public static func makeDismiss(identifier: String, perform: @escaping @MainActor () -> Void) -> Action {
      Action(
        title: String(localized: "Dismiss", bundle: .module), systemImage: EditorSymbol.action(.dismiss).systemImage,
        identifier: identifier, isEnabled: true, isIconOnly: true, perform: perform)
    }
  }

  /// The text of the bar.
  let message: Message

  /// The button of the bar, or `nil` for no button.
  let action: Action?

  /// The Dismiss button of the bar after ``action``, or `nil` for none.
  let dismiss: Action?

  /// The accessibility identifier of the whole bar, or `nil` for none.
  let identifier: String?

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.statusBarActionStyle) private var actionStyle

  /// Makes the bar of one message.
  ///
  /// - Parameters:
  ///   - message: The text of the bar.
  ///   - action: The button of the bar, or `nil` for no button.
  ///   - identifier: The accessibility identifier of the whole bar, or `nil`
  ///     for none. The ``Message/identifier`` of the message names its text.
  public init(message: Message, action: Action?, identifier: String? = nil) {
    self.init(message: message, action: action, dismiss: nil, identifier: identifier)
  }

  /// Makes the bar of one message with a button and a Dismiss button after it.
  ///
  /// - Parameters:
  ///   - message: The text of the bar.
  ///   - action: The button of the bar, or `nil` for no button.
  ///   - dismiss: The Dismiss button after `action`, or `nil` for none. Make
  ///     it with ``Action/makeDismiss(identifier:perform:)``. It has the same
  ///     style as `action`. Its identifier must not be the identifier of
  ///     `action`: a style of the environment can give each button a scope
  ///     named by its identifier, such as the focus scope
  ///     `agentControl:<identifier>` of AgentViewKit, and two scopes with one
  ///     name at one path stop a debug build.
  ///   - identifier: The accessibility identifier of the whole bar, or `nil`
  ///     for none. The ``Message/identifier`` of the message names its text.
  public init(message: Message, action: Action?, dismiss: Action?, identifier: String? = nil) {
    assert(
      action?.identifier == nil || action?.identifier != dismiss?.identifier,
      "The button and the Dismiss button of a status bar have the same identifier \"\(action?.identifier ?? "")\". "
        + "Give each button its own identifier.")
    self.message = message
    self.action = action
    self.dismiss = dismiss
    self.identifier = identifier
  }

  /// The title line of the message, with its symbol in the tone of its
  /// severity, the button of the action, and the Dismiss button.
  public var body: some View {
    StatusTitleLayout(
      title: message.title, explanation: message.explanation, textLabel: message.textLabel,
      identifier: message.identifier
    ) {
      EditorSymbolImage(systemName: message.symbolName, tone: message.severity.tone, isLive: message.isOngoing)
        .help(message.symbolHelp ?? "")
        .accessibilityHidden(true)
    } action: {
      if let action {
        actionButton(action)
      }
      if let dismiss {
        actionButton(dismiss)
      }
    }
    // A bar is chrome, so a neutral symbol keeps the vibrant `.secondary`,
    // and the explanation (a `PlacedLabel`) has the vibrant secondary
    // foreground (D110).
    .onChrome()
    .contentTile()
    .statusBarPlacementSurface(radius: editorStyle.radii.l)
    .accessibilityElement(children: .contain)
    .accessibilityLabel(message.title)
    .modifier(BarIdentifier(identifier: identifier))
  }

  /// The button of `action`, in the style of the environment, or in
  /// ``GlassStatusBarActionStyle`` when the environment has no style.
  ///
  /// - Parameter action: The action of the button.
  /// - Returns: The styled button.
  @ViewBuilder
  private func actionButton(_ action: Action) -> some View {
    let configuration = StatusBarActionConfiguration(action: action, button: StatusBarActionButton(action: action))
    if let actionStyle {
      actionStyle.makeBody(configuration: configuration)
    } else {
      GlassStatusBarActionStyle().makeBody(configuration: configuration)
    }
  }
}

/// The accessibility identifier of a bar, when it has one.
private struct BarIdentifier: ViewModifier {
  /// The identifier, or `nil` for none.
  let identifier: String?

  func body(content: Content) -> some View {
    if let identifier {
      content.accessibilityIdentifier(identifier)
    } else {
      content
    }
  }
}

#Preview("Each severity") {
  VStack(alignment: .leading) {
    ForEach(StylePreviewFixtures.statusMessages, id: \.identifier) { message in
      StatusBar(message: message, action: nil)
    }
  }
  .padding()
}

#Preview("Long status text") {
  StatusBar(message: StylePreviewFixtures.longStatusMessage, action: StylePreviewFixtures.statusAction(isEnabled: true))
    .frame(width: StylePreviewFixtures.narrowWidth)
    .padding()
}

#Preview("Short title, long explanation and a button") {
  StatusBar(
    message: StylePreviewFixtures.longExplanationStatusMessage,
    action: StylePreviewFixtures.statusAction(isEnabled: true)
  )
  .frame(width: StylePreviewFixtures.narrowWidth)
  .padding()
}

#Preview("Only a title line") {
  VStack(alignment: .leading) {
    StatusBar(message: StylePreviewFixtures.titleOnlyStatusMessage, action: nil)
    StatusBar(
      message: StylePreviewFixtures.titleOnlyStatusMessage, action: StylePreviewFixtures.statusAction(isEnabled: true))
  }
  .padding()
}

#Preview("A button and a Dismiss button") {
  VStack(alignment: .leading) {
    ForEach([nil, StylePreviewFixtures.narrowWidth], id: \.self) { width in
      StatusBar(
        message: StylePreviewFixtures.longStatusMessage, action: StylePreviewFixtures.statusAction(isEnabled: true),
        dismiss: .makeDismiss(identifier: "preview-status-dismiss", perform: {})
      )
      .frame(width: width)
    }
  }
  .padding()
}

#Preview("Bar with its buttons") {
  VStack(alignment: .leading) {
    ForEach([true, false], id: \.self) { isEnabled in
      StatusBar(
        message: StylePreviewFixtures.failureStatusMessage,
        action: StylePreviewFixtures.statusAction(isEnabled: isEnabled))
    }
  }
  .padding()
}
