import EditorCommands
import EditorSwiftUI
import FoundationModelsACP
import FoundationModelsACPClient

/// The kinds of the focus segments of the agent command scopes of the kit.
///
/// The kind of the scope of a tool call, ``toolCall``, and its segment are in
/// the style library, so that another kit names a tool call scope with no ACP
/// product. This extension adds the kinds whose segments take a subject of
/// the kit.
///
/// An ``AgentThreadView`` adds the segment `agentThread:<sessionId>`. In that
/// scope, each message row adds `agentMessage:<rowKey>`, each permission
/// request card adds `agentRequest:<id>`, and each tool call card adds
/// `agentToolCall:<toolCallId>`. Each other row of the thread adds the
/// segment of its kind and its row key: `agentThought:<rowKey>`,
/// `agentTerminal:<rowKey>`, `agentPlan:<rowKey>`, `agentCompaction:<rowKey>`,
/// `agentError:<rowKey>`, `agentSessionMessage:<rowKey>` and
/// `agentUnknownUpdate:<rowKey>`. Thus a host selects each row from the
/// focused path, with no scope of its own. The id of a request is the
/// `uuidString` of the local id of the `PendingPermissionRequest`. The id of
/// a tool call is its ACP `toolCallId`. A host registers its own commands for
/// a message, a request, a tool call or another row in these scopes, for
/// example with `requires: .enclosing(AgentScopeKind.message)`.
///
/// Of the agent verbs, the context menu of a tool call shows Copy Tool Call
/// alone (card ^twkd2yt). Each other row of that menu is a command that a
/// host or another kit registers for ``toolCall``. The kind text is the
/// contract, so the other kit does not link this kit.
///
/// Each attachment chip, image, artifact file and attachment inspector adds
/// `agentAttachment:<id>` (AVK-11). The id is the ``AttachmentID`` of the
/// file. The scope registers the ``AgentAttachmentVerb`` commands at its own
/// path, so the attachment verbs work also in an inspector of the host,
/// outside each thread scope.
///
/// ``SwiftUI/View/agentCommandScope(connection:)`` adds
/// `agentConnection:<id>`, with the id that the host gives. The scope has no
/// subject and registers no command. It is the parent of the request deck of
/// a connection while no session scope is in the window, so that each card
/// of the deck gets its own scope.
///
/// Each ``SideQuestionCard`` adds `agentSideCard:<sessionId>` (D205). The id
/// is the `sessionId` of the fork that the card shows. The card registers
/// the ``SideCardVerb`` commands at its own path, and the subject of its
/// segment is the `SessionModel` of the fork.
///
/// Each ``CodeBlockView`` of an answer adds `agentCodeBlock:<id>/<index>`
/// in the scope of its message. The id is the id of the ``ResponseView``,
/// and the index is the index of the segment of the block. The scope gives
/// the code of the block to the context of the commands, and it is no item:
/// its context menu shows the verbs of the message and Copy Code Block.
///
/// Each control in a bar of a thread, such as Send, the permission-mode
/// picker or the composer editor, adds `agentControl:<identifier>`. The id is
/// the accessibility identifier of the control, such as `prompt-submit`. The
/// scope makes the control a target of the EditorKit jump and navigation. It
/// gives no subject, and it is no item: a command at its path acts on the
/// thread.
///
/// Each item scope gives its live object as the subject of its segment, and a
/// command reads it with `@FromTarget`:
///
/// | Kind | Subject |
/// | --- | --- |
/// | ``thread`` | the `SessionModel` |
/// | ``message`` | the `TranscriptEntry` of the message |
/// | ``request`` | the `PendingPermissionRequest` |
/// | ``elicitation`` | the `PendingElicitation` |
/// | ``toolCall`` | the `ToolCallEntry` |
/// | ``thought`` | the `ThoughtEntry` |
/// | ``terminal`` | the `TerminalEntry` |
/// | ``plan`` | the `PlanTranscriptEntry` |
/// | ``compaction`` | the `CompactionEntry` |
/// | ``error`` | the `ErrorEntry` |
/// | ``sessionMessage`` | the `SessionMessageEntry` |
/// | ``unknownUpdate`` | the `UnknownEntry` |
/// | ``attachment`` | the ``Attachment`` |
/// | ``sideCard`` | the `SessionModel` of the fork |
///
/// ```swift
/// @FromTarget(kind: AgentScopeKind.message) var entry: TranscriptEntry?
/// ```
nonisolated extension AgentScopeKind {
  /// The kind of the scope of a thread.
  public static let thread = "agentThread"

  /// The kind of the agent command scope of a connection
  /// (``SwiftUI/View/agentCommandScope(connection:)``).
  public static let connection = "agentConnection"

  /// The kind of the scope of a message row.
  public static let message = "agentMessage"

  /// The kind of the scope of a permission request card.
  public static let request = "agentRequest"

  /// The kind of the scope of an elicitation card: a form card or a URL
  /// card.
  public static let elicitation = "agentElicitation"

  /// The kind of the scope of an attachment: a chip, an image, an artifact
  /// file or the attachment inspector.
  public static let attachment = "agentAttachment"

  /// The kind of the scope of a control in a bar of a thread, such as Send
  /// or the composer editor (`agentControlScope(_:corners:)`).
  public static let control = "agentControl"

  /// The kind of the own scope of a composer that is in no agent command
  /// scope (``PromptInputView``). The scope holds Send Message, Send Now,
  /// Stop and Leave Composer of the composer (``ComposerCommandRegistration``).
  public static let composer = "agentComposer"

  /// The kind of the scope of a side card of `/btw` (``SideQuestionCard``).
  public static let sideCard = "agentSideCard"

  /// The kind of the scope of a thought row.
  public static let thought = "agentThought"

  /// The kind of the scope of a terminal row.
  public static let terminal = "agentTerminal"

  /// The kind of the scope of a plan row.
  public static let plan = "agentPlan"

  /// The kind of the scope of a compaction row.
  public static let compaction = "agentCompaction"

  /// The kind of the scope of an error row.
  public static let error = "agentError"

  /// The kind of the scope of the row of a message between two sessions.
  public static let sessionMessage = "agentSessionMessage"

  /// The kind of the scope of the row of an update that the client does not
  /// know.
  public static let unknownUpdate = "agentUnknownUpdate"

  /// The kind of the scope of the transcript of a thread: the list of the
  /// rows in ``ConversationView`` (``AgentKeyScope/transcript``).
  public static let transcript = "agentTranscript"

  /// The kind of the scope of the request deck of a thread
  /// (``RequestDeck``, ``AgentKeyScope/requestDeck``).
  public static let requestDeck = "agentRequestDeck"

  /// The kinds of the item scopes in a thread.
  ///
  /// An attachment is an item, so the context menu of an attachment in a
  /// message shows the attachment verbs and not the verbs of the message. A
  /// side card is an item, so its context menu shows the side card verbs and
  /// not the verbs of the thread. Each row of a thread is an item, so the
  /// context menu of a thought shows no verb of a message.
  static let items: Set<String> = [
    message, request, elicitation, toolCall, attachment, sideCard, thought, terminal, plan, compaction, error,
    sessionMessage, unknownUpdate,
  ]

  /// The segment of the agent command scope of a connection.
  ///
  /// - Parameter id: The id of the connection that the host gives.
  /// - Returns: The segment `agentConnection:<id>`.
  static func connection(_ id: String) -> FocusSegment {
    FocusSegment(kind: connection, id: id)
  }

  /// The segment of the scope of a message row.
  ///
  /// - Parameter rowKey: The row key of the transcript entry of the message.
  /// - Returns: The segment `agentMessage:<rowKey>`.
  static func message(rowKey: String) -> FocusSegment {
    FocusSegment(kind: message, id: rowKey)
  }

  /// The segment of the scope of a permission request card.
  ///
  /// - Parameter id: The local id of the pending request.
  /// - Returns: The segment `agentRequest:<uuidString>`.
  static func request(_ id: PendingPermissionRequest.ID) -> FocusSegment {
    FocusSegment(kind: request, id: id.uuidString)
  }

  /// The segment of the scope of an elicitation card.
  ///
  /// - Parameter id: The local id of the pending elicitation.
  /// - Returns: The segment `agentElicitation:<uuidString>`.
  static func elicitation(_ id: PendingElicitation.ID) -> FocusSegment {
    FocusSegment(kind: elicitation, id: id.uuidString)
  }

  /// The segment of the scope of an attachment.
  ///
  /// - Parameter id: The identifier of the attachment.
  /// - Returns: The segment `agentAttachment:<id>`.
  static func attachment(_ id: AttachmentID) -> FocusSegment {
    FocusSegment(kind: attachment, id: id.rawValue)
  }

  /// The segment of the scope of a side card.
  ///
  /// - Parameter id: The `sessionId` of the fork that the card shows.
  /// - Returns: The segment `agentSideCard:<sessionId>`.
  static func sideCard(_ id: SessionId) -> FocusSegment {
    FocusSegment(kind: sideCard, id: id.rawValue)
  }

  /// The kind of the scope of a ``CodeBlockView`` of an answer or of a tool
  /// call card (``AgentCodeBlockScope``).
  static let codeBlock = "agentCodeBlock"

  /// The segment of the scope of a ``CodeBlockView`` of an answer.
  ///
  /// - Parameters:
  ///   - responseID: The id of the ``ResponseView`` of the block, unique in
  ///     the thread.
  ///   - index: The index of the segment of the block in the text of the
  ///     response (``MarkdownCodeFences``).
  /// - Returns: The segment `agentCodeBlock:<responseID>/<index>`.
  static func codeBlock(responseID: String, index: Int) -> FocusSegment {
    codeBlock(identifier: "\(responseID)/\(index)")
  }

  /// The segment of the scope of a ``CodeBlockView``, by the id of the
  /// block.
  ///
  /// - Parameter identifier: The id of the block, unique in the thread, such
  ///   as the accessibility identifier of the raw input block of a tool call
  ///   card (``ToolCallView/inputIdentifier(for:)``).
  /// - Returns: The segment `agentCodeBlock:<identifier>`.
  static func codeBlock(identifier: String) -> FocusSegment {
    FocusSegment(kind: codeBlock, id: identifier)
  }

  /// The segment of the scope of a control in a bar of a thread.
  ///
  /// - Parameter identifier: The accessibility identifier of the control,
  ///   such as `prompt-submit`.
  /// - Returns: The segment `agentControl:<identifier>`.
  static func control(_ identifier: String) -> FocusSegment {
    FocusSegment(kind: control, id: identifier)
  }

  /// The segment of the own scope of a composer that is in no agent command
  /// scope: `agentComposer`.
  static var composerSegment: FocusSegment {
    FocusSegment(kind: composer)
  }

  /// The last item segment of `path`, or `nil` when the path has no item
  /// segment.
  ///
  /// - Parameter path: The invocation path of a command.
  /// - Returns: The segment of the message, the request, the tool call, the
  ///   attachment or the side card.
  static func item(in path: FocusPath) -> FocusSegment? {
    path.segments.last { items.contains($0.kind) }
  }
}

/// The order of each command of a permission card in the group
/// `agentRequest` of the Session menu, and in the item group of the context
/// menu of the card. A lower value comes first.
///
/// The approve commands come first and the reject commands after them, each
/// one-time answer before its other forms. Each value is below 2, so the
/// commands of an elicitation card (Send Answer, Decline Request, Cancel
/// Request, from order 2 in the same group) come after them.
nonisolated enum PermissionSlot {
  /// The group of the commands of a request card in the Session menu.
  static let menuGroup = "agentRequest"
  /// The context menu group of the commands of a permission card: the group
  /// of the actions on the item.
  static let contextMenuGroup = Slot.itemGroup
  /// Approve Request.
  static let approve: Double = 0
  /// Approve Always.
  static let approveAlways: Double = 0.25
  /// Approve and Switch to Auto Mode.
  static let approveAndSwitchToAuto: Double = 0.5
  /// Reject Request.
  static let reject: Double = 1
  /// Reject Always.
  static let rejectAlways: Double = 1.25
  /// Reject with Comment… (``PermissionCommandsMount``).
  static let rejectWithComment: Double = 1.5
  /// Show Terminal or Hide Terminal (``PermissionCommandsMount``).
  static let toggleTerminal: Double = 1.75
}

/// The named group and order values of the menu and context menu places of
/// the verbs. A lower value comes first.
nonisolated private enum Slot {
  /// The order of the first row in a group.
  static let first: Double = 0
  /// The order of the second row in a group.
  static let second: Double = 1
  /// The order of the third row in a group.
  static let third: Double = 2
  /// The order of the fourth row in a group.
  static let fourth: Double = 3
  /// The order of the fifth row in a group.
  static let fifth: Double = 4
  /// The context menu group of the actions on the item, such as Copy Message.
  static let itemGroup = 0
  /// The context menu group of the navigation rows, such as Next Prompt.
  static let navigationGroup = 1
}

nonisolated extension AgentCommandVerb {
  /// The place of the verb in the menu bar (AVK-1).
  ///
  /// Each verb has a place, because the main menu, the context menus and the
  /// palette show the same commands for the same focus (TestudoApp D41).
  ///
  /// | Menu | Verbs |
  /// | --- | --- |
  /// | ``EditorCommands/MenuPath/session`` | Send Message, Send Now, Stop, Move Focus to Composer, Mention…, Leave Composer, Approve Request, Approve Always, Approve and Switch to Auto Mode, Reject Request, Reject Always, Copy Thread, Export as Markdown…, Fork from Here |
  /// | View | Previous Prompt, Next Prompt, Previous Request, Next Request, Expand All, Scroll to Top, Scroll to Bottom, Show Details, Go to Parent Session, Open Child Session, Previous Sibling Session, Next Sibling Session, Jump to Session, Show Context Use |
  /// | Edit | Copy Message, Copy Code Block, Copy Tool Call, Copy Request, Copy Session Title, Find Next, Find Previous, Clear Search Hits |
  ///
  /// EditorKit puts the rows of the Edit path right after the Cut, Copy and
  /// Paste rows of the system Edit menu, so Copy Message is next to Copy.
  /// Find Next, Find Previous and Clear Search Hits are in a find group of
  /// their own in the Edit menu, in the order of the Find submenu of a Mac
  /// app (HIG The menu bar; TestudoApp D207 (f)). In each pair of the View
  /// menu, Previous comes before Next, as Show Previous Tab comes before Show
  /// Next Tab in the Window menu (HIG The menu bar; card ^twkd2yt).
  /// Fork from Here is after Export as Markdown…, in the same order as the
  /// buttons of ``MessageActions``. In the Session menu, it acts on the
  /// selected message.
  public var menu: MenuPlacement? {
    switch self {
    case .send: MenuPlacement(path: .session, group: "agentPrompt", order: Slot.first)
    case .sendNow: MenuPlacement(path: .session, group: "agentPrompt", order: Slot.second)
    case .cancel: MenuPlacement(path: .session, group: "agentPrompt", order: Slot.third)
    case .focusComposer: MenuPlacement(path: .session, group: "agentComposer", order: Slot.first)
    case .insertMention: MenuPlacement(path: .session, group: "agentComposer", order: Slot.second)
    case .leaveComposer: MenuPlacement(path: .session, group: "agentComposer", order: Slot.third)
    case .approvePending:
      MenuPlacement(path: .session, group: PermissionSlot.menuGroup, order: PermissionSlot.approve)
    case .approveAlways:
      MenuPlacement(path: .session, group: PermissionSlot.menuGroup, order: PermissionSlot.approveAlways)
    case .approveAndSwitchToAuto:
      MenuPlacement(
        path: .session, group: PermissionSlot.menuGroup, order: PermissionSlot.approveAndSwitchToAuto)
    case .rejectPending:
      MenuPlacement(path: .session, group: PermissionSlot.menuGroup, order: PermissionSlot.reject)
    case .rejectAlways:
      MenuPlacement(path: .session, group: PermissionSlot.menuGroup, order: PermissionSlot.rejectAlways)
    case .copyThread: MenuPlacement(path: .session, group: "agentThread", order: Slot.first)
    case .exportMarkdown: MenuPlacement(path: .session, group: "agentThread", order: Slot.second)
    case .forkFromHere: MenuPlacement(path: .session, group: "agentThread", order: Slot.third)
    case .jumpToPrevious: MenuPlacement(path: .view, group: "agentPrompts", order: Slot.first)
    case .jumpToNext: MenuPlacement(path: .view, group: "agentPrompts", order: Slot.second)
    case .previousRequest: MenuPlacement(path: .view, group: "agentRequests", order: Slot.first)
    case .nextRequest: MenuPlacement(path: .view, group: "agentRequests", order: Slot.second)
    case .toggleExpandAll: MenuPlacement(path: .view, group: "agentThread", order: Slot.first)
    case .scrollToTop: MenuPlacement(path: .view, group: "agentThread", order: Slot.second)
    case .scrollToBottom: MenuPlacement(path: .view, group: "agentThread", order: Slot.third)
    case .toggleErrorDetails: MenuPlacement(path: .view, group: "agentThread", order: Slot.fourth)
    case .copyMessage: MenuPlacement(path: .edit, group: "agentClipboard", order: Slot.first)
    case .copyCodeBlock: MenuPlacement(path: .edit, group: "agentClipboard", order: Slot.second)
    case .copyToolCall: MenuPlacement(path: .edit, group: "agentClipboard", order: Slot.third)
    case .copyRequest: MenuPlacement(path: .edit, group: "agentClipboard", order: Slot.fourth)
    case .copySessionTitle: MenuPlacement(path: .edit, group: "agentClipboard", order: Slot.fifth)
    case .goToParent: MenuPlacement(path: .view, group: "agentSessions", order: Slot.first)
    case .openChild: MenuPlacement(path: .view, group: "agentSessions", order: Slot.second)
    case .previousSibling: MenuPlacement(path: .view, group: "agentSessions", order: Slot.third)
    case .nextSibling: MenuPlacement(path: .view, group: "agentSessions", order: Slot.fourth)
    case .jumpToSession: MenuPlacement(path: .view, group: "agentSessions", order: Slot.fifth)
    case .findNextHit: MenuPlacement(path: .edit, group: "agentFind", order: Slot.first)
    case .findPreviousHit: MenuPlacement(path: .edit, group: "agentFind", order: Slot.second)
    case .clearSearchHits: MenuPlacement(path: .edit, group: "agentFind", order: Slot.third)
    case .showContextUse: MenuPlacement(path: .view, group: "agentStatusBar", order: Slot.first)
    }
  }

  /// The place of the verb in the context menu of an item (AVK-1), or `nil`
  /// when the verb is not in a context menu.
  ///
  /// The context menu of a message shows Copy Message and Fork from Here,
  /// then Previous Prompt and Next Prompt. The context menu of a permission
  /// request card shows Approve Request, Approve Always, Approve and Switch to
  /// Auto Mode, Reject Request, Reject Always (``PermissionSlot``) and Copy
  /// Request, and the context menu of an elicitation card shows Send Answer,
  /// Decline Request, Cancel Request (``ElicitationView``) and Copy Request.
  /// The context menu of a tool call shows Copy Tool Call, and the context
  /// menu of an error row shows Show Details. ``itemKinds`` tells the item.
  /// The context menu of a fenced code block in rendered Markdown shows Copy
  /// Code Block (``isVisible(in:)``).
  public var contextMenu: ContextMenuPlacement? {
    switch self {
    case .copyMessage: ContextMenuPlacement(group: Slot.itemGroup, order: Slot.first)
    case .copyCodeBlock: ContextMenuPlacement(group: Slot.itemGroup, order: Slot.second)
    case .forkFromHere: ContextMenuPlacement(group: Slot.itemGroup, order: Slot.third)
    case .insertMention: ContextMenuPlacement(group: Slot.itemGroup, order: Slot.first)
    case .jumpToPrevious: ContextMenuPlacement(group: Slot.navigationGroup, order: Slot.first)
    case .jumpToNext: ContextMenuPlacement(group: Slot.navigationGroup, order: Slot.second)
    case .approvePending:
      ContextMenuPlacement(group: PermissionSlot.contextMenuGroup, order: PermissionSlot.approve)
    case .approveAlways:
      ContextMenuPlacement(group: PermissionSlot.contextMenuGroup, order: PermissionSlot.approveAlways)
    case .approveAndSwitchToAuto:
      ContextMenuPlacement(
        group: PermissionSlot.contextMenuGroup, order: PermissionSlot.approveAndSwitchToAuto)
    case .rejectPending:
      ContextMenuPlacement(group: PermissionSlot.contextMenuGroup, order: PermissionSlot.reject)
    case .rejectAlways:
      ContextMenuPlacement(group: PermissionSlot.contextMenuGroup, order: PermissionSlot.rejectAlways)
    case .copyRequest: ContextMenuPlacement(group: Slot.itemGroup, order: Slot.third)
    case .copyToolCall, .toggleErrorDetails: ContextMenuPlacement(group: Slot.itemGroup, order: Slot.first)
    default: nil
    }
  }

  /// The SF Symbol of the verb.
  public var icon: String {
    switch self {
    case .send, .sendNow: AgentSymbol.send
    case .cancel: AgentSymbol.stop
    case .approvePending: AgentSymbol.accept
    case .approveAlways: AgentSymbol.acceptAlways
    case .approveAndSwitchToAuto: EditorSymbol.tool(.switchMode).systemImage
    case .rejectPending: AgentSymbol.reject
    case .rejectAlways: AgentSymbol.rejectAlways
    case .previousRequest, .previousSibling: EditorSymbol.action(.back).systemImage
    case .nextRequest, .nextSibling: EditorSymbol.action(.forward).systemImage
    case .jumpToNext: AgentSymbol.nextPrompt
    case .jumpToPrevious: AgentSymbol.previousPrompt
    case .copyThread: AgentSymbol.copyThread
    case .exportMarkdown: AgentSymbol.save
    case .forkFromHere: AgentSymbol.fork
    case .copyMessage, .copyCodeBlock, .copyToolCall, .copyRequest, .copySessionTitle: AgentSymbol.copy
    case .toggleErrorDetails: AgentSymbol.details
    case .toggleExpandAll: AgentSymbol.expandAll
    case .scrollToTop: AgentSymbol.scrollToTop
    case .scrollToBottom: AgentSymbol.scrollToBottom
    case .focusComposer: AgentSymbol.focusComposer
    case .leaveComposer: EditorSymbol.action(.back).systemImage
    case .insertMention: AgentSymbol.mention
    case .goToParent: AgentSymbol.parentSession
    case .openChild: AgentSymbol.childSession
    case .jumpToSession: AgentSymbol.jumpToSession
    case .findNextHit: AgentSymbol.nextHit
    case .findPreviousHit: AgentSymbol.previousHit
    case .clearSearchHits: AgentSymbol.clearHits
    case .showContextUse: AgentSymbol.contextUse
    }
  }

  /// The presentation of the verb in the surfaces of EditorKit: the id, the
  /// title, the icon, the menu and the context menu of the verb, and the
  /// key of its definition (``AgentKeymap/definitionKey(of:)``), so that a
  /// menu shows the key. A verb whose keys bind at the scope of a list has no
  /// key in its definition. The keys of a verb of
  /// ``AgentKeymap/textInputVerbs`` yield to an editable text view that has
  /// the focus.
  var presentation: AgentCommandPresentation {
    AgentCommandPresentation(
      id: id, title: title, icon: icon, menu: menu, contextMenu: contextMenu,
      key: AgentKeymap.definitionKey(of: self),
      keysYieldToTextInput: AgentKeymap.textInputVerbs.contains(self))
  }

  /// The kinds of the item scopes that the verb acts on, and whose context
  /// menu shows the verb, or none for a verb of the thread.
  ///
  /// A crumb of the session path is a scope of EditorKit
  /// (`FocusSegment.editorBreadcrumbKind`), not an item of the thread.
  var itemKinds: Set<String> {
    switch self {
    case .copyMessage, .forkFromHere, .jumpToNext, .jumpToPrevious: [AgentScopeKind.message]
    case .approvePending, .approveAlways, .approveAndSwitchToAuto, .rejectPending, .rejectAlways:
      [AgentScopeKind.request]
    case .copyRequest: [AgentScopeKind.request, AgentScopeKind.elicitation]
    case .copyToolCall: [AgentScopeKind.toolCall]
    case .toggleErrorDetails: [AgentScopeKind.error]
    case .copySessionTitle: [FocusSegment.editorBreadcrumbKind]
    default: []
    }
  }

  /// The payload key that the item of the invocation path gives, or `nil`
  /// when the verb does not act on the item.
  var itemPayloadKey: String? {
    switch self {
    case .copyMessage, .forkFromHere: AgentCommandPayload.messageKey
    case .approvePending, .approveAlways, .approveAndSwitchToAuto, .rejectPending, .rejectAlways, .copyRequest:
      AgentCommandPayload.requestKey
    case .copyToolCall: AgentCommandPayload.toolCallKey
    case .toggleErrorDetails: AgentCommandPayload.entryKey
    case .copySessionTitle: AgentCommandPayload.sessionKey
    default: nil
    }
  }

  /// The innermost segment of `path` of an item that the verb acts on
  /// (``itemKinds``), or `nil` when the path has none. Its id is the payload
  /// value of the item (``itemPayloadKey``).
  ///
  /// - Parameter path: The invocation path.
  /// - Returns: The segment.
  func itemSegment(in path: FocusPath) -> FocusSegment? {
    path.segments.last { itemKinds.contains($0.kind) }
  }

  /// The title of the verb in a state: the title of the second state of a
  /// toggle while the toggle is on, Collapse All and Hide Details, and the
  /// fixed ``title`` otherwise.
  ///
  /// - Parameter isOn: Whether the toggle is in its second state: each row
  ///   is expanded, or the details of the error row show.
  /// - Returns: The title.
  func title(isOn: Bool) -> String {
    switch self {
    case .toggleExpandAll where isOn: String(localized: "Collapse All", bundle: .module)
    case .toggleErrorDetails where isOn: String(localized: "Hide Details", bundle: .module)
    default: title
    }
  }

  /// Tells if the title of the verb names the state of the target, so its
  /// definition reads the title at each show: Expand All and Collapse All,
  /// Show Details and Hide Details (HIG Menus, "Toggled items").
  var hasStateTitle: Bool {
    switch self {
    case .toggleExpandAll, .toggleErrorDetails: true
    default: false
    }
  }

  /// Tells if the menus, the context menus and the palette show the verb at
  /// `path`.
  ///
  /// A verb with no ``itemKinds`` shows at each path. At a path with no item
  /// segment, each verb shows. Its availability tells if it can run there:
  /// ``copyMessage`` needs a message, so the Edit menu shows it disabled
  /// until a message has the focus. ``forkFromHere`` in the Session menu is
  /// the same. At a path in an item scope, a verb with ``itemKinds`` shows
  /// only for an item of one of those kinds. Thus the context menu of a
  /// message does not show Approve Request, and the context menu of a tool
  /// call shows Copy Tool Call alone of the agent verbs.
  ///
  /// - Parameter path: The invocation path.
  /// - Returns: `true` when the verb shows.
  func isVisible(at path: FocusPath) -> Bool {
    // Mention… acts on the composer, so the context menu of an item does not
    // show it. The composer and the thread show it.
    if self == .insertMention { return AgentScopeKind.item(in: path) == nil }
    guard !itemKinds.isEmpty, let item = AgentScopeKind.item(in: path) else { return true }
    return itemKinds.contains(item.kind)
  }

  /// Tells if the menus, the context menus and the palette show the verb in
  /// `context`.
  ///
  /// ``copyCodeBlock`` shows only in a fenced code block: the context has
  /// the code of a ``CodeBlockView`` of an answer
  /// (`CommandContext.codeBlockCode`), or the code block of EditorKit
  /// (`EditorCodeBlockScope.isInside(_:)`). The gate also matches the caret
  /// in a block, which a structural gate does not. Each other verb shows as
  /// ``isVisible(at:)`` tells for the path of the context.
  ///
  /// - Parameter context: The folded context of the invocation path.
  /// - Returns: `true` when the verb shows.
  func isVisible(in context: CommandContext) -> Bool {
    guard self != .copyCodeBlock else {
      return context.codeBlockCode != nil || EditorCodeBlockScope.isInside(context)
    }
    return isVisible(at: context.path)
  }

  /// Tells if the menus, the context menus and the palette show the verb
  /// only while it is available.
  ///
  /// ``clearSearchHits`` is available only while the thread has hits and no
  /// text input has the focus. A disabled row of it gives no help, so the
  /// Edit menu and the palette show it only while it can run (TestudoApp
  /// D207 (f)). Each other verb also shows when it is not available, with
  /// its reason.
  var isShownOnlyWhenAvailable: Bool {
    self == .clearSearchHits
  }
}
