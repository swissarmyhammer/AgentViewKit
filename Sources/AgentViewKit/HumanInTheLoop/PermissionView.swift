import EditorCommands
import EditorCommandsUI
import EditorCore
import EditorStyle
import EditorSwiftUI
import EditorTheme
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The in-thread card that asks the user for permission to do an operation
/// (plan.md §3.2 "Pending requests", §9 E, §12).
///
/// The card shows one `PendingPermissionRequest` of a `SessionModel`. It reads
/// each value from that request and from the session model in its body, and
/// keeps no copy of them.
///
/// The card is content in the transcript, so it has no fill and no glass. A
/// separator stroke marks its edge (`.inlineEdge(radius:)`,
/// D113). Its action buttons are EditorKit `EditorButton`s in the action look,
/// whose style comes from the surface of the card. In content, they use the
/// glass button style. In a ``RequestDeck`` in a bar of floating controls,
/// the card is on the glass of the deck, so they use the bordered button
/// style: a glass button on glass is glass on glass. A button with too little
/// room hides its caption and keeps its symbol, with its name as its label
/// and its tooltip. The card has these parts:
///
/// - The title of the request, and its description when it has one.
/// - The subject. For a tool call, the card shows the title and the kind of
///   the `ToolCallEntry` of the session model. For a command, the card shows
///   the command, the working directory, and, when the session model has the
///   related `TerminalEntry`, a button that shows the ``TerminalView`` of that
///   entry. The command and the working directory use the code font: the
///   `codeFont` of the EditorKit theme (the `code` font role).
/// - One button for each option of the request, in the order of
///   `PermissionPresentation.order(of:)`: the Mac order, with the answer that
///   people are most likely to choose, Approve, on the trailing side (D259,
///   HIG Alerts). The row is trailing-aligned. Each button shows the name of
///   its option. The kept answers and the unknown kinds are subdued
///   (``PermissionPresentation/isSecondary(kind:)``). No button is the
///   default button, and no button has a prominent style.
/// - A Reject with Comment… button before the Reject button, when the request
///   has a `reject_once` option. It shows the comment row: a comment field
///   and a Reject with Comment button.
/// - An Approve and Switch to Auto Mode button when
///   ``PermissionPresentation/autoModeOption(in:)`` gives an option for the
///   `configOptions` of the session model, and the request has an
///   `allow_once` option.
///
/// Each button runs a command (TestudoApp D137, D255, D258, D259). In the
/// scope of the card, the item scope `agentRequest:<id>` that the
/// ``RequestDeck`` gives the card in an agent command scope, each button is
/// an EditorKit `EditorButton(command:)`, so the menus, the palette and the
/// button run the same command:
///
/// - The button of an option stands in the scope of its option
///   (`agentPermissionOption:<optionId>`) and runs the command of its kind
///   (``PermissionPresentation/answerCommand(for:)``): Approve Request,
///   Approve Always, Reject Request or Reject Always, or Select Answer, with
///   a neutral symbol, for a kind that the kit does not know. The command
///   selects the option of the button at once, also a reject option: Reject
///   sends no comment. The card registers these commands at its own scope
///   whatever groups the host turns off, so it stays answerable.
/// - Reject with Comment… (`agent.rejectWithComment`) shows the comment row
///   and moves the focus into its field. In the comment row, Reject with
///   Comment selects the `reject_once` option. A comment that is not empty
///   then goes out as the next prompt, because the wire has no field for a
///   comment (`Docs/decisions/permission-ux.md`).
/// - Approve and Switch to Auto Mode (`agent.approveAndSwitchToAuto`)
///   selects the `allow_once` option, then sets the mode option to
///   ``PermissionPresentation/autoModeValue``. This is the order of
///   `Docs/decisions/permission-ux.md`.
/// - Show Terminal or Hide Terminal (`agent.toggleTerminal`) shows or hides
///   the terminal of a command subject.
///
/// Then the keymap binds the keys. The card has no default action (D259): a
/// permission request is a choice that a person must read before it acts,
/// so Return on the card answers nothing. Return and Command-Return in the
/// comment field run Reject with Comment, the default action of the comment
/// row. Esc is Cancel Edit while an edit of the field is in progress, and
/// with no edit it is Cancel Request (`edit.cancel`): it cancels the request
/// (outcome `cancelled`). The answer commands have no key. Out of the scope
/// of the card, or with no command system, the keys bind nothing, and each
/// button runs its action directly.
///
/// The session model removes the request when it resolves, so the host
/// removes the card. The card answers only while the session model holds the
/// request: an answer after the request resolved does nothing.
///
/// The view keeps the selected reject option and the comment in state. Give
/// each request its own view identity, for example with `.id(request.id)`.
///
/// The texts of the card do not use a fixed vertical size. A text with a
/// fixed vertical size gives its full wrapped height at a narrow width as
/// its minimum height. ``AgentThreadView`` shows the card outside its scroll
/// view, so a `NavigationSplitView` column then gives that large minimum
/// size to its window.
public struct PermissionView: View {
  /// The accessibility identifier of the card.
  public static let identifier = "permission-card"
  /// The accessibility identifier of the title.
  public static let titleIdentifier = "permission-title"
  /// The accessibility identifier of the subject.
  public static let subjectIdentifier = "permission-subject"
  /// The accessibility identifier of the folder chip of a command subject.
  public static let commandFolderIdentifier = "permission-command-folder"
  /// The start of the accessibility identifier of each option button.
  public static let optionIdentifierPrefix = "permission-option-"
  /// The accessibility identifier of the text view of the comment field.
  public static let commentIdentifier = "permission-comment"
  /// The accessibility identifier of the Reject with Comment button of the
  /// comment row.
  public static let commentSubmitIdentifier = "permission-comment-submit"
  /// The accessibility identifier of the Reject with Comment… button, which
  /// shows the comment row.
  public static let rejectWithCommentIdentifier = "permission-reject-with-comment"
  /// The accessibility identifier of the "switch to auto" button.
  public static let switchToAutoIdentifier = "permission-switch-auto"
  /// The accessibility identifier of the button that shows the terminal.
  public static let terminalLinkIdentifier = "permission-terminal-link"

  /// The symbol of the title.
  static let symbol = AgentSymbol.userAction
  /// The symbol of a tool call subject.
  static let toolCallSymbol = EditorSymbol.tool(.other).systemImage
  /// The symbol of a command subject.
  static let commandSymbol = EditorSymbol.tool(.execute).systemImage
  /// The symbol of the button that shows or hides the terminal.
  static let terminalLinkSymbol = EditorSymbol.tool(.execute).systemImage
  /// The symbol of Reject with Comment… and of Reject with Comment: a
  /// rejection that says something.
  static let rejectWithCommentSymbol = "text.bubble"
  /// The text that the empty comment field shows, the accessibility label of
  /// the field, and its accessibility hint while it is empty, from the String
  /// Catalog of the kit.
  static var commentPlaceholder: String {
    String(localized: "Tell the agent what to do instead", bundle: .module)
  }
  /// The symbol of the Approve and Switch to Auto Mode button, which changes
  /// the session mode: the symbol of its command.
  static let switchToAutoSymbol = AgentCommandVerb.approveAndSwitchToAuto.icon

  /// The symbol of the button of an option.
  ///
  /// - Parameter kind: The kind of the option.
  /// - Returns: The accept symbols for the allow kinds, the reject symbols
  ///   for the reject kinds, and the unknown symbol for a kind that the kit
  ///   does not know.
  static func optionSymbol(for kind: PermissionOptionKind) -> String {
    switch kind {
    case .allowOnce: AgentSymbol.accept
    case .allowAlways: AgentSymbol.acceptAlways
    case .rejectOnce: AgentSymbol.reject
    case .rejectAlways: AgentSymbol.rejectAlways
    case .unknown: ItemStatus.unknown.systemImage
    }
  }

  /// The accessibility identifier of the button of an option.
  ///
  /// - Parameter id: The `optionId` of the option.
  /// - Returns: `permission-option-<id>`.
  public static func optionIdentifier(for id: PermissionOptionId) -> String {
    AccessibilityIdentifier.make(prefix: optionIdentifierPrefix, value: id.rawValue)
  }

  /// The pending request to answer.
  let request: PendingPermissionRequest

  /// The session model that holds the request.
  let session: SessionModel

  /// Whether the card shows the comment row.
  @State private var showsComment = false

  /// The path of the scope of the comment field that Reject with Comment…
  /// gives the focus to when the field is in the window, or `nil` when no
  /// such move waits.
  @State private var pendingCommentFocus: FocusPath?

  /// The model of the text of the comment field.
  @State private var comment = OwnModelSlot(editable: true)

  /// Whether the card shows the related terminal.
  @State private var showsTerminal = false

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.placedSecondary) private var placedSecondary
  @Environment(\.permissionAnswerReport) private var reportAnswer

  /// The report that gets the method of each request that the Approve and
  /// Switch to Auto Mode button starts, or `nil`.
  @Environment(\.requestStartReport) private var reportRequestStart

  /// The command system of the window, or `nil`.
  @Environment(\.commandSystem) private var commandSystem

  /// The agent command system of the enclosing agent command scope, or
  /// `nil` out of such a scope.
  @Environment(\.agentCommandSystem) private var agentCommandSystem

  /// The path of the nearest enclosing scope, or `nil` above each scope.
  @Environment(\.commandScopePath) private var scopePath

  /// The command groups that the host turns off.
  @Environment(\.agentCommandGroupsOff) private var groupsOff

  /// Makes the card of a pending permission request.
  ///
  /// - Parameters:
  ///   - request: A pending request of `session.pendingPermissions`.
  ///   - session: The session model that holds the request.
  public init(request: PendingPermissionRequest, session: SessionModel) {
    self.request = request
    self.session = session
  }

  // MARK: Body

  public var body: some View {
    let options = PermissionPresentation.order(of: request.request.options)
    let edgeRadius = editorStyle.radii[.large]
    ContentTileStack {
      header
    } body: {
      if let subject = request.request.subject {
        subjectView(for: subject)
      }
      optionButtons(for: options)
      if showsComment, let reject = rejectOnceOption {
        commentRow(for: reject)
      }
      switchToAutoButton(for: options)
    }
    .permissionCommands(at: cardSegment, place: .card, commandBlocks)
    .contentTile()
    .frame(maxWidth: .infinity, alignment: .leading)
    // The card is a focusable view of its item scope, so a jump or a move
    // lands the focus on the card and not on the beacon of the scope. The
    // card shows that focus as the focused fill of its surface, never as an
    // outline (EditorKit style.md, "Selection and focus"), and the system
    // focus effect stays off. The card draws its content edge only when its
    // host does not draw the edge.
    .requestCardOwnSurface { $0.inlineEdge(radius: edgeRadius) }
    .requestCardFocus(takesDefaultFocus: true)
    .accessibilityElement(children: .contain)
    .accessibilityLabel(request.request.title)
    .accessibilityIdentifier(Self.identifier)
    .accessibilityFocusTarget(Self.identifier)
    .cardMinimumHeight()
  }

  /// The title and the description.
  private var header: some View {
    VStack(alignment: .leading, spacing: editorStyle.spacing.xs) {
      Label(request.request.title, columnSymbol: Self.symbol)
        .font(editorTheme.font(for: .ui, style: .headline))
        .fontWeight(editorStyle.symbolWeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(request.request.title)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier(Self.titleIdentifier)
      if let description = request.request.description {
        Text(description)
          .font(editorTheme.font(for: .ui, style: .callout))
          .foregroundStyle(placedSecondary)
      }
    }
  }

  // MARK: Subject

  /// The view of the subject of the request.
  ///
  /// - Parameter subject: The ACP subject.
  /// - Returns: The tool call summary, the command with its terminal link, or
  ///   no view for a subject kind that the kit does not know.
  @ViewBuilder
  private func subjectView(for subject: RequestPermissionSubject) -> some View {
    switch subject {
    case .toolCall(let toolCall):
      toolCallSummary(id: toolCall.toolCall.toolCallId)
    case .command(let command):
      commandSummary(of: command)
    case .unknown:
      EmptyView()
    }
  }

  /// The title and the kind of the tool call with `id`, and the files of the
  /// call as the path chips of its tool call row.
  ///
  /// The file is what the person approves, and the title is the words of the
  /// agent, so the chips of the locations of the call show under the title,
  /// with the identifiers of the chips of the tool call row
  /// (``ToolCallView/locationIdentifier(for:index:)``).
  ///
  /// - Parameter id: The id of the tool call.
  /// - Returns: The summary from the `ToolCallEntry` of the session model:
  ///   its title, or "Tool call" for no title or an empty title, then the
  ///   readable name of its kind, or no kind for no kind or a kind that the
  ///   kit does not know. A call that the session model does not have shows
  ///   the title "Tool call" and no kind. The summary never shows the id:
  ///   the inspector shows it.
  private func toolCallSummary(id: ToolCallId) -> some View {
    let entry = session.transcript.entry(withID: .wire(.toolCall(id)))?.toolCall
    let locations = entry.map {
      ToolCallBody.chipLocations($0.locations, notShownBy: [], id: TranscriptEntry.ID.wire(.toolCall(id)).rowKey)
    } ?? []
    return VStack(alignment: .leading, spacing: editorStyle.spacing.xs) {
      HStack(spacing: editorStyle.spacing.s) {
        Label(Self.toolCallTitle(entry?.title), columnSymbol: Self.toolCallSymbol)
        if let kind = entry?.kind.flatMap(Self.kindName) {
          Text(kind)
            .font(editorTheme.font(for: .ui, style: .caption))
            .foregroundStyle(placedSecondary)
        }
      }
      .accessibilityElement(children: .combine)
      .accessibilityIdentifier(Self.subjectIdentifier)
      if !locations.isEmpty {
        ToolCallLocationChips(locations: locations)
      }
    }
  }

  /// The title of the tool call summary.
  ///
  /// - Parameter title: The title of the tool call, or `nil`.
  /// - Returns: `title`, or the ``ToolCallView`` localized "Tool call" for no
  ///   title or an empty title.
  static func toolCallTitle(_ title: String?) -> String {
    ToolCallView.displayTitle(title ?? "")
  }

  /// The name of a tool kind that the tool call summary shows.
  ///
  /// - Parameter kind: The ACP kind of the tool.
  /// - Returns: The ``InspectionText/kind(_:locale:)`` name of the kind, or
  ///   `nil` for a kind that the kit does not know: the card shows no wire
  ///   value.
  static func kindName(_ kind: ToolKind) -> String? {
    if case .unknown = kind { return nil }
    return InspectionText.kind(kind)
  }

  /// The command, its working directory, and the link to its terminal.
  ///
  /// The folder is the ``AgentPathChip`` of the folder on its own line, under
  /// the command, with the whole width of the card: with less room it drops
  /// its parent folder, then its name, and keeps its symbol. The subject
  /// keeps its spoken text, "Command <command>, in <folder>", because a
  /// person who approves a command must hear where it runs.
  ///
  /// - Parameter command: The ACP command subject.
  /// - Returns: The summary, with the terminal link when the session model
  ///   has the `TerminalEntry` of the command.
  private func commandSummary(of command: CommandPermissionSubject) -> some View {
    VStack(alignment: .leading, spacing: editorStyle.spacing.s) {
      VStack(alignment: .leading, spacing: editorStyle.spacing.xs) {
        Label {
          PlacedLabel(verbatim: command.command)
        } icon: {
          SymbolColumnImage(name: Self.commandSymbol)
        }
        .font(editorTheme.codeFont)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
          String(localized: "Command \(command.command), in \(command.cwd.rawValue)", bundle: .module)
        )
        .accessibilityIdentifier(Self.subjectIdentifier)
        AgentPathChip(path: command.cwd.rawValue, isFolder: true, identifier: Self.commandFolderIdentifier)
      }
      if let terminalId = command.terminalId,
        let entry = session.transcript.entry(withID: .wire(.terminal(terminalId)))?.terminal
      {
        terminalLink(to: entry)
      }
    }
  }

  /// The button that shows or hides the terminal, and the terminal.
  ///
  /// - Parameter entry: The related terminal entry of the session model.
  /// - Returns: The link and, while it is open, the ``TerminalView``.
  private func terminalLink(to entry: TerminalEntry) -> some View {
    VStack(alignment: .leading, spacing: editorStyle.spacing.s) {
      Group {
        if commandsBound {
          EditorButton(command: .toggleTerminal, look: .action)
        } else {
          EditorButton(terminalLinkTitle, systemImage: Self.terminalLinkSymbol, look: .action) {
            showsTerminal.toggle()
          }
        }
      }
      .accessibilityIdentifier(Self.terminalLinkIdentifier)
      if showsTerminal {
        TerminalView(entry: entry)
      }
    }
  }

  /// The title of the button that shows or hides the terminal, from the
  /// String Catalog of the kit.
  private var terminalLinkTitle: String {
    if showsTerminal {
      String(localized: "Hide Terminal", bundle: .module)
    } else {
      String(localized: "Show Terminal", bundle: .module)
    }
  }

  // MARK: Options

  /// One button for each option, and the Reject with Comment… button before
  /// the button of the `reject_once` option, in a trailing-aligned row.
  ///
  /// - Parameter options: The ACP options in display order.
  /// - Returns: The row of buttons.
  private func optionButtons(for options: [FoundationModelsACP.PermissionOption]) -> some View {
    let split = options.firstIndex { $0.kind == .rejectOnce } ?? options.endIndex
    return HStack(spacing: editorStyle.spacing.s) {
      Spacer(minLength: 0)
      ForEach(options[..<split], id: \.optionId) { option in
        optionButton(for: option)
      }
      if rejectOnceOption != nil {
        rejectWithCommentButton
      }
      ForEach(options[split...], id: \.optionId) { option in
        optionButton(for: option)
      }
    }
  }

  /// The button of one option, with the weight of its kind: a kept answer
  /// or an unknown kind is subdued
  /// (``PermissionPresentation/isSecondary(kind:)``).
  ///
  /// In the scope of the card, the button runs the answer verb of the kind
  /// of its option in the scope of that option, and shows the name of the
  /// option. Out of that scope, it selects the option directly.
  ///
  /// - Parameter option: The ACP option.
  /// - Returns: The button.
  @ViewBuilder
  private func optionButton(for option: FoundationModelsACP.PermissionOption) -> some View {
    let emphasis: EditorButton.Emphasis = PermissionPresentation.isSecondary(kind: option.kind) ? .subdued : .normal
    let identifier = Self.optionIdentifier(for: option.optionId)
    if commandsBound {
      let choice = PermissionOptionChoice(option)
      EditorButton(command: PermissionPresentation.answerCommand(for: option.kind), look: .action, emphasis: emphasis)
        .accessibilityIdentifier(identifier)
        .commandScope(segment: AgentScopeKind.permissionOption(option.optionId)) { $0.permissionOption = choice }
        .targetable(.targetable)
    } else {
      EditorButton(option.name, systemImage: Self.optionSymbol(for: option.kind), look: .action, emphasis: emphasis) {
        answer(with: option, comment: nil)
      }
      .accessibilityIdentifier(identifier)
    }
  }

  /// The Reject with Comment… button, which shows the comment row.
  private var rejectWithCommentButton: some View {
    Group {
      if commandsBound {
        EditorButton(command: .rejectWithComment, look: .action, emphasis: .subdued)
      } else {
        EditorButton(
          String(localized: "Reject with Comment…", bundle: .module), systemImage: Self.rejectWithCommentSymbol,
          look: .action, emphasis: .subdued
        ) { showsComment = true }
      }
    }
    .accessibilityIdentifier(Self.rejectWithCommentIdentifier)
  }

  /// The comment row of the `reject_once` option: the comment field and its
  /// Reject with Comment button.
  ///
  /// The field is a kit one-line field (``AgentOneLineField``). In the scope
  /// of the card, the row has its own scope (`agentPermissionComment:<id>`),
  /// whose default action is Reject with Comment, with
  /// `takesReturnInFields`: Return and Command-Return in the field run it,
  /// and the commit of the field only keeps the text. Esc (Cancel Edit) puts
  /// back the comment that the field had when it got the focus, and a focus
  /// loss keeps the comment. Both end the edit and select nothing, so Esc in
  /// the field never answers the request.
  ///
  /// - Parameter option: The `reject_once` option of the request.
  /// - Returns: The row.
  @ViewBuilder
  private func commentRow(for option: FoundationModelsACP.PermissionOption) -> some View {
    let row = HStack(spacing: editorStyle.spacing.s) {
      AgentOneLineField(model: commentModel, identifier: Self.commentIdentifier, placeholder: Self.commentPlaceholder)
      Group {
        if commandsBound {
          EditorButton(command: .rejectWithComment, look: .action)
        } else {
          EditorButton(
            String(localized: "Reject with Comment", bundle: .module), systemImage: Self.rejectWithCommentSymbol,
            look: .action
          ) { answer(with: option, comment: commentText) }
        }
      }
      .accessibilityIdentifier(Self.commentSubmitIdentifier)
    }
    if commandsBound {
      let segment = AgentScopeKind.permissionComment(request.id)
      row
        .permissionCommands(at: segment, place: .commentRow, commandBlocks)
        .commandScope(segment: segment)
        .targetable(.childrenOnly)
        .task(id: pendingCommentFocus) { await focusCommentField() }
    } else {
      row
    }
  }

  /// The Approve and Switch to Auto Mode button, when the card offers it.
  ///
  /// - Parameter options: The ACP options in display order.
  /// - Returns: The button in a trailing-aligned row, or no view.
  @ViewBuilder
  private func switchToAutoButton(for options: [FoundationModelsACP.PermissionOption]) -> some View {
    if let modeOption = PermissionPresentation.autoModeOption(in: session.configOptions ?? []),
      let allow = options.first(where: { $0.kind == .allowOnce })
    {
      HStack {
        Spacer(minLength: 0)
        Group {
          if commandsBound {
            EditorButton(command: AgentCommandVerb.approveAndSwitchToAuto.id, look: .action)
          } else {
            EditorButton(
              AgentCommandVerb.approveAndSwitchToAuto.title, systemImage: Self.switchToAutoSymbol, look: .action
            ) { switchToAuto(allow: allow, modeOption: modeOption) }
          }
        }
        .accessibilityIdentifier(Self.switchToAutoIdentifier)
      }
    }
  }

  // MARK: Commands

  /// The segment of the scope of the card, `agentRequest:<id>`.
  private var cardSegment: FocusSegment {
    AgentScopeKind.request(request.id)
  }

  /// Whether the card is in its own scope in an agent command scope, so its
  /// buttons run the commands of the registry. Out of that scope, each
  /// button runs its action directly.
  private var commandsBound: Bool {
    agentCommandSystem != nil && RequestCardScope.isOwn(scopePath, card: cardSegment)
  }

  /// The `reject_once` option of the request, which Reject with Comment
  /// selects, or `nil`.
  private var rejectOnceOption: FoundationModelsACP.PermissionOption? {
    request.request.options.first { $0.kind == .rejectOnce }
  }

  /// The blocks of the commands that the card binds at its scope and at the
  /// scope of its comment row.
  private var commandBlocks: PermissionCommandBlocks {
    var blocks = PermissionCommandBlocks()
    blocks.session = session
    blocks.requestStartReport = reportRequestStart
    blocks.answersInMenus = !groupsOff.contains(.control)
    blocks.isPending = { isPending }
    blocks.cancel = { [session, request] in session.startCancelPermission(request.id) }
    blocks.canRejectWithComment = { rejectOnceOption != nil && isPending }
    blocks.showComment = { card in showComment(at: card) }
    blocks.sendComment = { invocation in sendComment(at: invocation) }
    blocks.hasTerminal = { hasTerminalLink }
    blocks.showsTerminal = { showsTerminal }
    blocks.toggleTerminal = { showsTerminal.toggle() }
    return blocks
  }

  /// Whether the card shows a link to the terminal of its command subject.
  private var hasTerminalLink: Bool {
    guard case .command(let command) = request.request.subject, let terminalId = command.terminalId else {
      return false
    }
    return session.transcript.entry(withID: .wire(.terminal(terminalId)))?.terminal != nil
  }

  /// The longest time that Reject with Comment… waits for the field of the
  /// comment row to be in the window before it gives the field the focus.
  static let commentFocusBound = Duration.seconds(1)

  /// Reject with Comment… at the scope of the card: shows the comment row,
  /// and asks the row to move the focus into its field
  /// (``focusCommentField()``).
  ///
  /// - Parameter card: The path of the scope of the card.
  private func showComment(at card: FocusPath) {
    showsComment = true
    pendingCommentFocus = card.appending(AgentScopeKind.permissionComment(request.id))
      .appending(.editor(id: Self.commentIdentifier))
  }

  /// Moves the focus into the comment field that Reject with Comment… asked
  /// for, when the field is in the window within ``commentFocusBound``. The
  /// task of the comment row runs it, so the wait ends when the row leaves
  /// the window.
  private func focusCommentField() async {
    guard let field = pendingCommentFocus, let geometry = commandSystem?.geometry else { return }
    _ = await geometry.requestFocus(at: field, within: Self.commentFocusBound)
    pendingCommentFocus = nil
  }

  /// Reject with Comment at the scope of the comment row: commits the
  /// in-place edit of the field (`edit.commit`, when the field has an edit in
  /// progress), and then runs Reject Request with the `reject_once` option and
  /// the comment.
  ///
  /// - Parameter invocation: The path where the command runs, such as the
  ///   path of the field.
  private func sendComment(at invocation: FocusPath) {
    guard let registry = commandSystem?.registry, let reject = rejectOnceOption else { return }
    _ = registry.perform(.commitEdit, at: invocation)
    let payload = AgentCommandPayload.permission(request: request.id, option: reject.optionId, comment: commentText)
    _ = registry.perform(AgentCommandVerb.rejectPending.id, at: invocation, payload: payload)
  }

  // MARK: Actions

  /// The text of the comment field with no white space at its ends, or
  /// `nil` when it is empty.
  private var commentText: String? {
    let text = commentModel.text.trimmingCharacters(in: .whitespacesAndNewlines)
    return text.isEmpty ? nil : text
  }

  /// Selects `option` on the session model, then sends the comment as the
  /// next prompt, with `SessionModel.answerPermission(_:option:comment:reporting:)`.
  /// Out of the scope of the card, the buttons call it.
  ///
  /// The card makes one ``PermissionAnswer``, gives its option and comment to
  /// the session model, and reports the same value through
  /// ``SwiftUI/EnvironmentValues/permissionAnswerReport`` in the same step.
  ///
  /// - Parameters:
  ///   - option: The option that the user selected.
  ///   - comment: The comment of the user, or `nil`.
  private func answer(with option: FoundationModelsACP.PermissionOption, comment: String?) {
    guard isPending else { return }
    let answer = PermissionAnswer(option: option.optionId, comment: comment)
    session.answerPermission(request.id, option: answer.option, comment: answer.comment)
    reportAnswer?(answer)
  }

  /// Selects `allow` on the session model, then sets the mode option to auto.
  /// Out of the scope of the card, the button calls it.
  ///
  /// - Parameters:
  ///   - allow: The `allow_once` option of the request.
  ///   - modeOption: The option that
  ///     ``PermissionPresentation/autoModeOption(in:)`` gave.
  private func switchToAuto(allow: FoundationModelsACP.PermissionOption, modeOption: SessionConfigOption) {
    guard isPending else { return }
    session.startApproveAndSwitchToAuto(
      request.id, option: allow.optionId, modeOption: modeOption, reporting: reportRequestStart)
  }

  /// The model of the text of the comment field. The first read makes an
  /// empty model.
  private var commentModel: EditorModel {
    comment.model(text: "")
  }

  /// Whether the session model still holds the request. An answer after the
  /// request resolved does nothing.
  private var isPending: Bool {
    session.pendingPermissions.contains { $0.id == request.id }
  }
}

/// One answer that a ``PermissionView`` gave to the session model.
///
/// The card gives the option and the comment of this value to the session
/// model, and reports the same value through
/// ``SwiftUI/EnvironmentValues/permissionAnswerReport``. A test reads the report
/// to learn that the card handled a press, and which comment it gave. With no
/// comment, the session model sends no prompt.
struct PermissionAnswer: Equatable {
  /// The id of the option that the card selected.
  let option: PermissionOptionId

  /// The comment that goes out as the next prompt, or `nil` for no prompt.
  let comment: String?
}

extension EnvironmentValues {
  /// The ``ObservationReport`` that gets each ``PermissionAnswer`` of the
  /// nearest ``PermissionView``, or `nil`.
  ///
  /// The card calls the report in the same step as it gives the answer to the
  /// session model.
  @Entry var permissionAnswerReport: ObservationReport<PermissionAnswer>? = nil
}

#Preview("Permission request") {
  let session = SessionModel.previewSample
  if let request = session.pendingPermissions.first {
    PermissionView(request: request, session: session)
  }
}
