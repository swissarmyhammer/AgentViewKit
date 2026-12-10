import EditorCommands
import FoundationModelsACP
import FoundationModelsACPClient

/// The verbs of the kit as EditorKit commands (plan.md §4.1, §11 decision 14).
///
/// Each verb has a stable ``id`` and a ``title``. An ``AgentCommandScope``
/// registers one command for each verb in the ambient `CommandSystem`, so the
/// command palette, the menus, and the keybindings editor show the verbs.
/// ``AgentKeymap`` gives the default keys.
///
/// A host can dispatch a verb by id through the registry of the system:
///
/// ```swift
/// system.registry.perform(AgentCommandVerb.cancel.id, at: path)
/// ```
public nonisolated enum AgentCommandVerb: String, CaseIterable, Sendable {
  /// Sends the text of the composer, or the text of the payload. It is the
  /// default action of the composer: Return in the editor runs it
  /// (``ComposerCommandRegistration``).
  case send

  /// Sends the text of the composer, or the text of the payload, at once
  /// while a turn of the agent runs. It is not available while no turn
  /// runs. Its key is Command-Return in the composer.
  case sendNow

  /// Cancels the work of the session: the open prompts, the background work,
  /// and the requests that wait for the user.
  case cancel

  /// Selects an allow option of a pending permission request.
  case approvePending

  /// Selects a reject option of a pending permission request.
  case rejectPending

  /// Brings the request before the front request of the ``RequestDeck`` to
  /// the front. It is not available at the first request, or with one
  /// request or none.
  case previousRequest

  /// Brings the request after the front request of the ``RequestDeck`` to
  /// the front. It is not available at the last request, or with one
  /// request or none.
  case nextRequest

  /// Scrolls the thread list to the next prompt: the next user message
  /// after the focused row, or after the first row in view when no row has
  /// the focus. From a focused row, the focus moves to the prompt row
  /// (``PromptJump``).
  case jumpToNext

  /// Scrolls the thread list to the previous prompt: the previous user
  /// message before the focused row, or before the first row in view when no
  /// row has the focus. From a focused row, the focus moves to the prompt row
  /// (``PromptJump``).
  case jumpToPrevious

  /// Copies the messages of the thread as plain text.
  case copyThread

  /// Saves the thread as a Markdown file (D202). The save panel shows the
  /// default file name and the default folder of the session. The text
  /// comes from `SessionModel.markdown(options:)`, with no thoughts.
  case exportMarkdown

  /// Gives one message to the fork action of the host (D205): the message of
  /// the payload, or the message of the context menu or of the selection.
  /// An agent message gives ``ForkSide/after``, and a user message gives
  /// ``ForkSide/before`` and its text. With no fork action of the host
  /// (``SwiftUI/View/onForkFromHere(unavailableReason:_:)``), the verb is not
  /// in the registry (TestudoApp D164).
  case forkFromHere

  /// Copies the Markdown of one message: the message of the payload, or the
  /// message of the context menu.
  case copyMessage

  /// Copies the code of one fenced code block, with no fence lines: the
  /// block of the payload, the ``CodeBlockView`` of an answer that holds the
  /// focus or the context menu, or the block of the caret or of the context
  /// menu in a rendered Markdown view (D185). The palette and the context
  /// menu show it only in a code block. The Copy button of a code block
  /// view of an answer copies the same code (task ^4g2xbx1, which replaces
  /// D193 (f)).
  case copyCodeBlock

  /// Expands each item of the thread, or collapses each item when all items
  /// are expanded.
  case toggleExpandAll

  /// Scrolls the thread list to the first loaded item. It does not load
  /// the earlier items that Load Earlier did not load: in a long thread,
  /// the list goes to the first item of the loaded pages, below the Load
  /// Earlier row. It does not move the focus, as Scroll to Bottom. It has
  /// no key: Home stays the first item. It is not available when the
  /// thread list is not shown, or when the list shows no item. While the
  /// top edge of the list is in view, it moves nothing.
  case scrollToTop

  /// Scrolls the thread list to the end and follows new items.
  case scrollToBottom

  /// Moves the keyboard focus to the composer.
  case focusComposer

  /// Moves the keyboard focus out of the editor of the composer, and keeps
  /// the draft (D137 (d)). It runs `nav.drillOut` when the window has it,
  /// and else the editor gives up the focus itself. It is available only
  /// while the editor of the composer has the focus, so it never takes the
  /// focus from another text input, such as a field of a request card. Its key is Escape in the composer, so Escape
  /// there never goes on to Stop.
  case leaveComposer

  /// Moves the keyboard focus to the composer, inserts `@` at the caret, and
  /// opens the `@` popup, so that the user picks a file or a mention (D199).
  /// The ``AgentCommandPayload/text(_:)`` payload gives another text to
  /// insert.
  case insertMention

  /// Shows the parent of the shown session. It is not available at a root
  /// session.
  case goToParent

  /// Shows a child of the shown session: the child of the payload, or the
  /// first child that is open. It is not available when the session has no
  /// child.
  case openChild

  /// Shows the next sibling of the shown session, in announce order. It is
  /// not available at the last sibling.
  case nextSibling

  /// Shows the previous sibling of the shown session, in announce order. It
  /// is not available at the first sibling.
  case previousSibling

  /// Shows a session that the user picks from the list of the descendants
  /// and the ancestors of the shown session, with the path of each. With the
  /// session of the payload, it shows that session at once.
  case jumpToSession

  /// Makes the next search hit of the thread current, in the order of the
  /// transcript, and scrolls to it (TestudoApp D207 (f)). After the last
  /// hit, it goes to the first hit and plays the system beep. It is not
  /// available when the thread has no hits, or when a text input has the
  /// focus: there, Command-G stays the find of the editor (D133).
  case findNextHit

  /// Makes the previous search hit of the thread current, in the order of
  /// the transcript, and scrolls to it (TestudoApp D207 (f)). Before the
  /// first hit, it goes to the last hit and plays the system beep. It is
  /// not available when the thread has no hits, or when a text input has
  /// the focus.
  case findPreviousHit

  /// Removes the search hits of the thread: it sets the binding of the
  /// host (``SwiftUI/View/transcriptSearchHits(_:)``) to `nil` (TestudoApp
  /// D207 (f)). Its key is Esc. It is available only when the thread has
  /// hits and no text input has the focus. The menus and the palette show it
  /// only when it is available. Otherwise it does not take Esc, and Esc
  /// goes on to Stop and then to `nav.drillOut` of the window.
  case clearSearchHits

  /// Opens the popover of the context gauge of the status bar of the
  /// composer, or closes it when it is open (Testudo D228). The popover
  /// shows the use of the context window as a donut chart with a legend
  /// (``ContextUsagePopover``). A click on the gauge item runs the verb. It
  /// is not available while no gauge item shows, or before the first
  /// `usage` update of the session. It has no default key; the user can
  /// bind one.
  case showContextUse

  /// The start of the id of each verb.
  public static let idPrefix = "agent."

  /// Whether the verb sends a prompt: Send Message and Send Now.
  var sends: Bool {
    self == .send || self == .sendNow
  }

  /// The command id of the verb, `agent.<verb>`.
  public var id: CommandID {
    CommandID(Self.idPrefix + rawValue)
  }

  /// The title that the menus and the palette show.
  public var title: String {
    switch self {
    case .send: String(localized: "Send Message", bundle: .module)
    case .sendNow: String(localized: "Send Now", bundle: .module)
    case .cancel: String(localized: "Stop", bundle: .module)
    case .approvePending: String(localized: "Approve Request", bundle: .module)
    case .rejectPending: String(localized: "Reject Request", bundle: .module)
    case .previousRequest: String(localized: "Previous Request", bundle: .module)
    case .nextRequest: String(localized: "Next Request", bundle: .module)
    case .jumpToNext: String(localized: "Next Prompt", bundle: .module)
    case .jumpToPrevious: String(localized: "Previous Prompt", bundle: .module)
    case .copyThread: String(localized: "Copy Thread", bundle: .module)
    case .exportMarkdown: String(localized: "Export as Markdown…", bundle: .module)
    case .forkFromHere: String(localized: "Fork from Here", bundle: .module)
    case .copyMessage: String(localized: "Copy Message", bundle: .module)
    case .copyCodeBlock: String(localized: "Copy Code Block", bundle: .module)
    case .toggleExpandAll: String(localized: "Expand or Collapse All", bundle: .module)
    case .scrollToTop: String(localized: "Scroll to Top", bundle: .module)
    case .scrollToBottom: String(localized: "Scroll to Bottom", bundle: .module)
    case .focusComposer: String(localized: "Focus Composer", bundle: .module)
    case .leaveComposer: String(localized: "Leave Composer", bundle: .module)
    case .insertMention: String(localized: "Mention…", bundle: .module)
    case .goToParent: String(localized: "Go to Parent Session", bundle: .module)
    case .openChild: String(localized: "Open Child Session", bundle: .module)
    case .nextSibling: String(localized: "Next Sibling Session", bundle: .module)
    case .previousSibling: String(localized: "Previous Sibling Session", bundle: .module)
    case .jumpToSession: String(localized: "Jump to Session…", bundle: .module)
    case .findNextHit: String(localized: "Find Next Hit", bundle: .module)
    case .findPreviousHit: String(localized: "Find Previous Hit", bundle: .module)
    case .clearSearchHits: String(localized: "Clear Search Hits", bundle: .module)
    case .showContextUse: String(localized: "Show Context Use", bundle: .module)
    }
  }

  /// The verb with the command id, or `nil` when the id is not a verb of
  /// the kit.
  ///
  /// - Parameter id: The command id.
  public init?(id: CommandID) {
    guard id.rawValue.hasPrefix(Self.idPrefix) else { return nil }
    self.init(rawValue: String(id.rawValue.dropFirst(Self.idPrefix.count)))
  }
}

/// The payload keys and the payload builders of the agent commands.
///
/// A command with no payload acts on the composer or on the first pending
/// request. A payload selects the text to send, or the request and the
/// option to answer.
public nonisolated enum AgentCommandPayload {
  /// The key of the text that ``AgentCommandVerb/send`` sends.
  public static let textKey = "text"

  /// The key of the raw identifier of the permission request to answer. For
  /// a session model, the value is the `uuidString` of the local id of the
  /// `PendingPermissionRequest`.
  public static let requestKey = "request"

  /// The key of the raw identifier of the permission option to select. For
  /// a session model, the value is the `optionId` of the ACP option.
  public static let optionKey = "option"

  /// The key of the id of the session that ``AgentCommandVerb/openChild``
  /// and ``AgentCommandVerb/jumpToSession`` show. The value is the raw
  /// `sessionId`.
  public static let sessionKey = "session"

  /// The key of the comment of a permission answer.
  public static let commentKey = "comment"

  /// The key of the message that ``AgentCommandVerb/copyMessage`` copies. For
  /// a session model, the value is the row key of the transcript entry.
  public static let messageKey = "message"

  /// The key of the code that ``AgentCommandVerb/copyCodeBlock`` copies.
  public static let codeKey = "code"

  /// The payload that sends `text`.
  ///
  /// - Parameter text: The text to send.
  /// - Returns: The payload.
  public static func text(_ text: String) -> CommandPayload {
    CommandPayload(values: [textKey: text])
  }

  /// The payload that answers a pending permission request of a session
  /// model with an option.
  ///
  /// - Parameters:
  ///   - request: The local id of the pending request. The payload holds its
  ///     `uuidString`.
  ///   - option: The `optionId` of the ACP option.
  ///   - comment: The comment of the user, or `nil`.
  /// - Returns: The payload.
  public static func permission(
    request: PendingPermissionRequest.ID, option: PermissionOptionId, comment: String? = nil
  ) -> CommandPayload {
    var values: [String: any Sendable] = [
      requestKey: request.uuidString, optionKey: option.rawValue,
    ]
    values[commentKey] = comment
    return CommandPayload(values: values)
  }

  /// The payload that names a session to show.
  ///
  /// - Parameter session: The id of the session.
  /// - Returns: The payload.
  public static func session(_ session: SessionId) -> CommandPayload {
    CommandPayload(values: [sessionKey: session.rawValue])
  }

  /// The payload that copies `code` with
  /// ``AgentCommandVerb/copyCodeBlock``.
  ///
  /// - Parameter code: The code to copy.
  /// - Returns: The payload.
  public static func code(_ code: String) -> CommandPayload {
    CommandPayload(values: [codeKey: code])
  }

  /// The string value of `key` in `payload`, or `nil`.
  ///
  /// - Parameters:
  ///   - key: The key of the value.
  ///   - payload: The payload, or `nil`.
  /// - Returns: The string.
  static func string(_ key: String, in payload: CommandPayload?) -> String? {
    payload?.value(for: key) as? String
  }
}

/// One agent command: a verb, the target that it acts on, and its payload.
///
/// The command is a value, as EditorKit requires. It holds its target
/// weakly, so a registry that outlives the thread view does not keep the
/// thread. A command with no target is unavailable.
///
/// The command reads the item of its invocation path with `@FromTarget`: the
/// live `TranscriptEntry` that a message scope gives, and the live
/// `PendingPermissionRequest` that a request scope gives.
nonisolated struct AgentCommand: EditorCommands.Command {
  /// The verb of the command.
  let verb: AgentCommandVerb

  /// The target that the command acts on.
  weak let target: AgentCommandTarget?

  /// The payload of the dispatch, or `nil`.
  let payload: CommandPayload?

  /// The transcript entry of the nearest message scope, or `nil`.
  @FromTarget(kind: AgentScopeKind.message) var message: TranscriptEntry?

  /// The pending request of the nearest request scope, or `nil`.
  @FromTarget(kind: AgentScopeKind.request) var request: PendingPermissionRequest?

  /// Makes the command of `verb` for `target`.
  ///
  /// - Parameters:
  ///   - verb: The verb of the command.
  ///   - target: The target that the command acts on, or `nil`.
  ///   - payload: The payload of the dispatch, or `nil`.
  init(verb: AgentCommandVerb, target: AgentCommandTarget?, payload: CommandPayload?) {
    self.verb = verb
    self.target = target
    self.payload = payload
  }

  var id: CommandID { verb.id }

  var title: String { verb.title }

  /// Tells if the verb can run at the target of the scope.
  ///
  /// A text input that has the focus does not change the availability. The
  /// key of a verb of ``AgentKeymap/textInputVerbs`` goes to the text input
  /// first (`CommandDefinition.keysYieldToTextInput`), and a menu click or
  /// the palette runs the verb.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: The availability.
  func availability(in context: CommandContext) -> Availability {
    CommandTargetAccess.availability(at: target, unavailable: .threadNotShown) { target in
      target.availability(of: verb, payload: payload(in: context), at: context.path)
    }
  }

  func run(in context: CommandContext) -> Bool {
    CommandTargetAccess.run(at: target) { $0.run(verb, payload: payload(in: context), at: context.path) }
  }

  /// The payload of the dispatch, with the item of the scope and the code
  /// of the code block of the context, when the payload does not name them.
  ///
  /// The scope of a ``CodeBlockView`` of an answer writes its code to
  /// `CommandContext.codeBlockCode`. EditorKit writes the fenced code block
  /// of the caret, or of the point of a context menu, to
  /// `CommandContext.codeBlock`. Thus Copy Code Block copies that block. The
  /// code of a code block view comes first. A payload that names the code
  /// wins.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: The payload.
  @MainActor private func payload(in context: CommandContext) -> CommandPayload? {
    let payload = itemPayload
    guard verb == .copyCodeBlock,
      AgentCommandPayload.string(AgentCommandPayload.codeKey, in: payload) == nil,
      let code = context.codeBlockCode ?? context.codeBlock?.text
    else { return payload }
    var values = payload?.values ?? [:]
    values[AgentCommandPayload.codeKey] = code
    return CommandPayload(values: values, objects: payload?.objects ?? [:])
  }

  /// The payload of the dispatch, with the item of the scope when the payload
  /// does not name an item.
  ///
  /// A context menu runs the command at the path of its item, and the scope
  /// of the item gives its live object. Thus Copy Message in the context menu
  /// of a message copies that message, and Approve Request in the context
  /// menu of a card answers that request. A payload that names an item wins,
  /// so a host that dispatches by id keeps the payload keys.
  @MainActor private var itemPayload: CommandPayload? {
    guard let key = verb.itemPayloadKey, AgentCommandPayload.string(key, in: payload) == nil,
      let id = itemID
    else { return payload }
    var values = payload?.values ?? [:]
    values[key] = id
    return CommandPayload(values: values, objects: payload?.objects ?? [:])
  }

  /// The payload value of the item that the scope gives for the verb: the row
  /// key of the message entry, or the `uuidString` of the local id of the
  /// pending request. `nil` when the verb does not act on an item, or when no
  /// scope gives an item of its kind.
  @MainActor private var itemID: String? {
    switch verb.itemPayloadKey {
    case AgentCommandPayload.messageKey: message?.rowKey
    case AgentCommandPayload.requestKey: request?.id.uuidString
    default: nil
    }
  }

  /// The EditorKit definition of `verb` for `target`.
  ///
  /// The definition comes from the presentation of the verb
  /// (``AgentCommandVerb/presentation``): the id, the title, the icon, the
  /// menu, the context menu and the first default key of ``AgentKeymap``.
  /// The menus and the palette show the verb in a context when
  /// ``isVisible(_:at:in:)`` tells so.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - target: The target that the command acts on.
  /// - Returns: The definition.
  static func definition(
    of verb: AgentCommandVerb, for target: AgentCommandTarget
  ) -> CommandDefinition {
    definition(of: verb, for: target, key: verb.presentation.key)
  }

  /// The EditorKit definition of `verb` for `target`, with `key` as the key
  /// of its definition in place of the key of ``AgentKeymap``.
  ///
  /// The scope of the composer gives Send Now the key Command-Return there
  /// (``ComposerCommandRegistration``).
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - target: The target that the command acts on.
  ///   - key: The CUA key of the definition, or `nil` for no key.
  /// - Returns: The definition.
  static func definition(
    of verb: AgentCommandVerb, for target: AgentCommandTarget, key: KeyChord?
  ) -> CommandDefinition {
    var presentation = verb.presentation
    presentation.key = key
    return CommandDefinition(
      presentation, target: target,
      isVisible: { [weak target] context in isVisible(verb, at: target, in: context) },
      make: { target, payload in AgentCommand(verb: verb, target: target, payload: payload) })
  }

  /// Tells if the menus, the context menus and the palette show `verb` in
  /// `context`.
  ///
  /// The verb shows when ``AgentCommandVerb/isVisible(in:)`` tells so. A
  /// verb that shows only while it is available
  /// (``AgentCommandVerb/isShownOnlyWhenAvailable``) also needs the
  /// availability of its command at `target`, so the Edit menu shows no
  /// disabled row of Clear Search Hits.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - target: The target that the command acts on, or `nil` when it is
  ///     gone.
  ///   - context: The folded context of the invocation path.
  /// - Returns: `true` when the verb shows.
  static func isVisible(
    _ verb: AgentCommandVerb, at target: AgentCommandTarget?, in context: CommandContext
  ) -> Bool {
    guard verb.isVisible(in: context) else { return false }
    guard verb.isShownOnlyWhenAvailable else { return true }
    let command = AgentCommand(verb: verb, target: target, payload: nil)
    return command.availability(in: context).isAvailable
  }

  /// The EditorKit definitions of each verb that `target` registers
  /// (``AgentCommandTarget/registers(_:)``).
  ///
  /// - Parameter target: The target that the commands act on.
  /// - Returns: One definition for each verb that the target registers, in
  ///   the order of the verbs.
  @MainActor static func definitions(for target: AgentCommandTarget) -> [CommandDefinition] {
    AgentCommandVerb.allCases.filter(target.registers).map { definition(of: $0, for: target) }
  }
}

/// The reason of a thread command that cannot run.
nonisolated extension Availability {
  /// The availability of a thread command whose scope or session is gone.
  static var threadNotShown: Availability {
    .unavailable(reason: String(localized: "The thread is not shown.", bundle: .module))
  }
}

/// The context key of the code of a ``CodeBlockView`` of an answer.
private nonisolated struct CodeBlockCodeKey: CommandContextKey {
  static let defaultValue: String? = nil
}

extension CommandContext {
  /// The code of the ``CodeBlockView`` of an answer whose scope holds the
  /// folded path, or `nil` when the path is in no such scope.
  ///
  /// The scope of the block (``AgentCodeBlockScope``) writes it. Copy Code
  /// Block copies it (``AgentCommandPayload/codeKey``).
  nonisolated var codeBlockCode: String? {
    get { self[CodeBlockCodeKey.self] }
    set { self[CodeBlockCodeKey.self] = newValue }
  }
}
