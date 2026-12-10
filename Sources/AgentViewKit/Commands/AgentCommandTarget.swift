import AppKit
import EditorCommands
import EditorCommandsUI
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The calls that the composer gives to the agent commands.
///
/// ``PromptInputView`` registers a hook in the ``AgentCommandTarget`` of its
/// scope, so that ``AgentCommandVerb/send`` submits the composer and
/// ``AgentCommandVerb/focusComposer`` focuses its editor. ``MessageActions``
/// loads the text of a message into the composer through the hook.
struct AgentComposerHook {
  /// The identity of the view that registered the hook.
  let owner: ObjectIdentifier

  /// Tells if a submit sends the text now.
  let canSubmit: @MainActor () -> Bool

  /// Submits the text of the composer. Returns the run of the submit hook
  /// of the host, or `nil` when the submit ended before the call returned.
  let submit: @MainActor () -> Task<Void, Never>?

  /// Replaces the text of the composer with the argument.
  let load: @MainActor (String) -> Void

  /// Moves the focus to the editor of the composer. Returns `true` when the
  /// focus moved.
  let focus: @MainActor () -> Bool

  /// Inserts the argument at the caret of the editor, and asks the editor
  /// for completions there.
  var insert: @MainActor (String) -> Void = { _ in }

  /// Tells if the editor of the composer is the first responder of its
  /// window, so Leave Composer has the editor to leave.
  var isEditing: @MainActor () -> Bool = { false }

  /// Moves the focus out of the editor of the composer, and keeps the
  /// draft. Returns `true` when the focus moved.
  var leave: @MainActor () -> Bool = { false }
}

/// The calls that the thread view gives to the session commands.
///
/// Which session a window shows is state of the view, so the commands do not
/// change a model: they ask the view to show another session.
///
/// The type is a class, so a mount can tell whether the target still holds
/// the navigation that the mount gave.
final class AgentSessionNavigation {
  /// Shows the session with an id.
  let show: (SessionId) -> Void

  /// Opens the list that lets the user jump to a session.
  let presentJump: () -> Void

  /// Makes the navigation.
  ///
  /// - Parameters:
  ///   - show: Shows the session with an id.
  ///   - presentJump: Opens the list that lets the user jump to a session.
  init(show: @escaping (SessionId) -> Void, presentJump: @escaping () -> Void) {
    self.show = show
    self.presentJump = presentJump
  }
}

/// The live objects that the agent commands act on (plan.md §4.1).
///
/// An ``AgentCommandScope`` owns one target and keeps its values current.
/// The views in the scope read the target from
/// ``SwiftUI/EnvironmentValues/agentCommandTarget``. They add the parts that
/// only they have: the scroll anchors of the list, the store of the expanded
/// items, and the composer. They dispatch their own verbs through
/// ``perform(_:payload:)``, so that a palette, a key, and a button run the
/// same command.
///
/// The target holds the `SessionModel` of the scope, and keeps no copy of its
/// values. Each availability check and each run reads the model again:
///
/// - Cancel is available when ``canCancel(_:)`` tells so: while the
///   `agentState` of the session model is `.running` or `.requiresAction`,
///   or while it is `.idle` and the session has a pending request. It calls
///   `SessionModel.cancel(meta:)`.
/// - Send with a text payload calls `SessionModel.startPrompt(text:reporting:)`
///   with ``requestStartReport``. The call starts a task that sends the text
///   as `session/prompt`.
/// - Approve Request, Approve Always, Reject Request and Reject Always read
///   `SessionModel.pendingPermissions`, and call
///   `selectPermission(_:option:)`. With no request in the payload, they
///   answer the front request (`SessionModel.frontRequest`) when it is a
///   permission request, else the first pending permission request. Each
///   one selects the option of its own kind
///   (``AgentCommandVerb/permissionKind``), or the option that the payload
///   or the scope of an option button names. Approve and Switch to Auto
///   Mode selects the `allow_once` option, then sets the `mode` config
///   option to auto mode (``PermissionPresentation/autoModeOption(in:)``).
/// - Previous and next read the layout of the ``RequestDeck`` of the session
///   (``RequestDeck/layout(requests:front:)``), and call
///   `SessionModel.bringToFront(_:)`.
/// - Copy reads the user message entries and the agent message entries of the
///   transcript. Jump goes to the next or the previous user message entry,
///   from the focused row, and gives the focus to that row (``PromptJump``).
///   Expand all gives each entry to the store, so that the store reads the
///   expanded policy for the entry.
/// - Export as Markdown is available when the transcript has a wire entry
///   (``SessionMarkdownExport/hasHistory(_:)``). It gives the export of the
///   session, with the name of the agent of ``connection``, to
///   ``markdownExports``, and the scope shows the save panel.
/// - A read-only session (`SessionModel.isReadOnly`, TestudoApp D208 (i))
///   has no verb of a group that changes the session in the registry
///   (``registers(_:)``): no Send, Move Focus to Composer, Mention…, Stop, Approve,
///   Reject or Fork from Here. The verbs that read stay. With the composer
///   of the host (``hasHostComposer``), Send, Move Focus to Composer and Mention…
///   are in the registry, and Send submits the composer, which gives the
///   prompt to the closure of the host. A Send with a text payload gives the
///   text to the closure of the host, as a typed message (Testudo D108 and
///   D100). While a closure of the host runs, Send takes no second submit
///   (``submitToHost(_:through:)``). With no composer of the host, a Send
///   with a text payload is not available, because the model refuses a
///   prompt.
/// - Fork from Here is in the registry only with the fork action of the host
///   (``forkFromHere``). It is disabled with the reason of the host, with no
///   message, or for a message with no `MessageId`. It gives the
///   ``ForkFromHereRequest`` of the message to the action.
/// - Find Next and Find Previous step the search hits of the thread
///   view (``transcriptSearch``). They are disabled while a text input has
///   the focus (``firstResponder``), so that Command-G stays the find of the
///   editor (D133), and when the thread has no hits.
/// - While the thread view shows the unavailable message of the host
///   (``isSessionUnavailable``), the verbs that read the text of the session
///   are not available, with the reason "The session is not available.":
///   Copy Message, Copy Thread, Copy Code Block, Copy Tool Call, Export as
///   Markdown…, Find Next, Find Previous, Clear Search Hits and Show
///   Details.
/// - Show Context Use toggles ``contextUse``, and the context item of the
///   status bar shows the popover (Testudo D228). It needs a gauge item
///   that shows (``ContextUsePresenter/hasAnchor``) and a `usage` update of
///   the session.
@MainActor
final class AgentCommandTarget {
  /// The kind of the focus segment of an agent command scope.
  static let segmentKind = AgentScopeKind.thread

  /// The session model that the commands act on, or `nil` when no scope
  /// gave one.
  var session: SessionModel?

  /// The pasteboard that ``AgentCommandVerb/copyThread`` writes to.
  var pasteboard: any Pasteboard = NSPasteboard.general

  /// The connection model of the agent of the session, or `nil` when the
  /// scope does not know it. ``AgentCommandVerb/exportMarkdown`` reads the
  /// name of the agent from it.
  weak var connection: ConnectionModel?

  /// The export of ``AgentCommandVerb/exportMarkdown`` that waits for the
  /// save panel of the scope.
  let markdownExports = MarkdownExportPresenter()

  /// The popover of the context gauge of the status bar, which
  /// ``AgentCommandVerb/showContextUse`` opens and closes.
  let contextUse = ContextUsePresenter()

  /// The report that gets the method of the request that
  /// ``AgentCommandVerb/cancel``, a ``AgentCommandVerb/send`` with a text
  /// payload or an answer verb of a permission request
  /// (``AgentCommandVerb/permissionKind``) starts, or `nil`.
  var requestStartReport: ObservationReport<String>?

  /// The store of the expanded items, or `nil` when no thread view is shown.
  var expandedBlocks: ExpandedBlocksStore?

  /// The scroll anchors of the thread list, or `nil` when no list is shown.
  var anchors: ScrollAnchorManager?

  /// The hook of the composer, or `nil` when no composer is in the scope.
  var composer: AgentComposerHook?

  /// The calls of the thread view that show another session, or `nil` when no
  /// thread view gave them.
  var navigation: AgentSessionNavigation?

  /// The search hits of the thread view, or `nil` when no thread view gave
  /// them.
  var transcriptSearch: TranscriptSearch?

  /// Whether the thread view shows the unavailable message of the host in
  /// place of the transcript (``SwiftUI/View/threadUnavailable(_:)``). While
  /// it is `true`, the verbs that need the transcript
  /// (``AgentCommandVerb/needsTranscript``) are not available. The thread
  /// view gives the value through the mount of the scope.
  var isSessionUnavailable = false

  /// The composer of the host for the read-only threads of the scope
  /// (``SwiftUI/View/threadComposer(placeholder:onSubmit:)``, TestudoApp
  /// D212), or `nil` when the host gives none. The owned scope gives the
  /// value through its mount, before it registers.
  var hostComposer: ThreadComposerRoute?

  /// Whether the host gives its composer to the read-only threads of the
  /// scope. While it is `true`, the scope of a read-only session registers
  /// the verbs of the group ``AgentCommandGroup/compose`` (``registers(_:)``).
  var hasHostComposer: Bool {
    hostComposer != nil
  }

  /// The run of the closure of the host that a submit started, or `nil`
  /// while no closure of the host runs. While it is not `nil`, Send Message
  /// takes no second submit, with or without a text payload
  /// (``submitToHost(_:through:)``).
  private var hostSubmission: Task<ComposerSubmitResult, Never>?

  /// The run of the last submit of the composer that Send started, or `nil`
  /// when that submit ended before Send returned (``AgentComposerHook/submit``).
  private var composerSubmission: Task<Void, Never>?

  /// Gives the first responder of the window of the scope, or `nil`. The
  /// mount of the scope gives it, and a test gives its own. The find verbs
  /// read it to learn if a text input has the focus (`TextInputFocus` (`AgentViewKitStyle`)).
  var firstResponder: @MainActor () -> NSResponder? = { nil }

  /// The fork action of the host, or `nil` when the host gives none. With
  /// no action, the scope does not register ``AgentCommandVerb/forkFromHere``
  /// (``registers(_:)``).
  var forkFromHere: ForkFromHereAction?

  /// The command system that the scope registered the commands in.
  var system: CommandSystem?

  /// The path of the scope in ``system``.
  var path: FocusPath?

  /// The focus move of the newest jump to a prompt that started at a
  /// focused row (``jump(forward:from:)``), or `nil` when no such jump ran
  /// since the last cancel. The task stays here when it ends, until the next
  /// jump, Move Focus to Composer or Mention… replaces or cancels it. Its result tells
  /// if the focus moved to the prompt row.
  private(set) var promptFocus: Task<Bool, Never>?

  /// The steps of the focus move of a jump to a prompt, or `nil` for the
  /// live steps of the window of the scope (``PromptJump/FocusMover/live(geometry:window:)``).
  /// A test gives its own steps.
  var promptFocusMover: PromptJump.FocusMover?

  /// Gives the window of the scope, or `nil`. The mount of the scope gives
  /// it.
  var window: @MainActor () -> NSWindow? = { nil }

  /// Makes a target with no model.
  init() {}

  /// The focus segment of the scope of `session`.
  ///
  /// The identifier is the `sessionId` of the session model. Thus two thread
  /// views of two sessions in one window have two scopes.
  ///
  /// - Parameter session: The session model of the scope.
  /// - Returns: The segment `agentThread:<sessionId>`.
  static func segment(for session: SessionModel) -> FocusSegment {
    FocusSegment(kind: segmentKind, id: session.sessionId.rawValue)
  }

  /// The focus path of the scope of the card of `request`, when the scope of
  /// `session` is the root of the path.
  ///
  /// A ``RequestDeck`` in the agent command scope of `session` adds this
  /// scope to the card of the request, in the scope of the deck.
  ///
  /// - Parameters:
  ///   - session: The session model of the scope.
  ///   - request: The pending permission request of the card.
  /// - Returns: The path
  ///   `agentThread:<sessionId>/agentRequestDeck/agentRequest:<uuidString>`.
  static func requestPath(in session: SessionModel, request: PendingPermissionRequest) -> FocusPath
  {
    AgentKeyScope.requestDeck.path(inThreadAt: .root(segment(for: session)))
      .appending(AgentScopeKind.request(request.id))
  }

  /// Tells if the scope registers `verb`.
  ///
  /// A verb that runs an action of the host is in the registry only when
  /// the host gives that action (TestudoApp D164): the registry has no
  /// command that cannot run. ``AgentCommandVerb/forkFromHere`` needs
  /// ``forkFromHere``.
  ///
  /// A read-only session (`SessionModel.isReadOnly`, TestudoApp D208 (i))
  /// cannot change, so the scope does not register a verb of a group that
  /// changes the session (``AgentCommandGroup/changesSession``): Send
  /// Message, Move Focus to Composer, Mention…, Stop, Approve Request, Reject
  /// Request and Fork from Here. The registry then shows no disabled row of
  /// them. The scope registers each other verb.
  ///
  /// When the host gives its composer to the read-only thread
  /// (``hasHostComposer``, TestudoApp D212 and D108), the scope also
  /// registers the verbs of the group ``AgentCommandGroup/compose``: Send
  /// Message, Move Focus to Composer and Mention…. The composer gives each prompt to
  /// the closure of the host, not to the session.
  ///
  /// - Parameter verb: The verb.
  /// - Returns: `true` when the scope registers the verb.
  func registers(_ verb: AgentCommandVerb) -> Bool {
    if verb.group.changesSession, session?.isReadOnly == true {
      return verb.group == .compose && hasHostComposer
    }
    return verb != .forkFromHere || forkFromHere != nil
  }

  // MARK: - Dispatch

  /// Dispatches `verb` through the registry of the scope.
  ///
  /// - Parameters:
  ///   - verb: The verb to run.
  ///   - payload: The payload of the dispatch, or `nil`.
  /// - Returns: `true` when a command ran. `false` when the scope has no
  ///   system, or when the command is not available.
  @discardableResult
  func perform(_ verb: AgentCommandVerb, payload: CommandPayload? = nil) -> Bool {
    AgentCommandDispatch.perform(verb.id, in: system, at: path, payload: payload)
  }

  /// Removes the composer hook when `owner` registered it.
  ///
  /// - Parameter owner: The identity of the view that goes away.
  func removeComposer(owner: ObjectIdentifier) {
    guard composer?.owner == owner else { return }
    composer = nil
  }

  /// Gives the first responder to the composer when the session has no
  /// transcript entry, and the thread shows or its scope got the focus
  /// (Testudo, 2026-11-20).
  ///
  /// EditorKit gives the focus of a scope to the content of the scope, and
  /// never to a view that a nested scope wraps. A host can put the composer
  /// in a scope of its own, so a focus on the thread scope lands on the
  /// beacon of the scope. In a thread with no message, the composer is the
  /// one place to work, so the hook of the composer takes the focus. The
  /// hook focuses the editor directly, so it records no new focus move. A
  /// move to a scope in the thread, such as an item, keeps its focus.
  ///
  /// - Parameter move: The newest focus move of ``system``, or `nil` when
  ///   the thread shows.
  /// - Returns: `true` when the composer took the focus.
  @discardableResult
  func focusComposerInEmptyThread(after move: FocusMove?) -> Bool {
    guard let session, session.transcript.isEmpty, let composer else { return false }
    if let move {
      guard move.path == path else { return false }
    }
    return composer.focus()
  }

  // MARK: - Availability

  /// Tells if `verb` can run now, with the reason when it cannot.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - origin: The invocation path of the command, or `nil`. Previous and
  ///     Next Prompt start at the focused row on the path (``PromptJump``).
  /// - Returns: The availability.
  func availability(
    of verb: AgentCommandVerb, payload: CommandPayload?, at origin: FocusPath? = nil
  ) -> Availability {
    guard let session else { return .threadNotShown }
    if let reason = unavailableSessionReason(of: verb)
      ?? readOnlyReason(of: verb, payload: payload, in: session)
      ?? missingPartReason(of: verb, payload: payload)
      ?? hostReason(of: verb, payload: payload, in: session)
      ?? textInputReason(of: verb)
    {
      return .unavailable(reason: reason)
    }
    guard isAvailable(verb, payload: payload, at: origin, in: session) else {
      return .unavailable(reason: Self.reason(for: verb, in: session))
    }
    return .available
  }

  /// The reason when the thread view shows the unavailable message of the
  /// host and `verb` needs the transcript, or `nil`.
  ///
  /// The check comes first: no message, no transcript, no list and no hit
  /// shows, so the state of the session is the reason, and not a missing
  /// part.
  ///
  /// - Parameter verb: The verb.
  /// - Returns: The reason for a verb that needs the transcript
  ///   (``AgentCommandVerb/needsTranscript``) while
  ///   ``isSessionUnavailable`` is `true`, else `nil`.
  private func unavailableSessionReason(of verb: AgentCommandVerb) -> String? {
    guard isSessionUnavailable, verb.needsTranscript else { return nil }
    return String(localized: "The session is not available.", bundle: .module)
  }

  /// The reason when `verb` would send a text to a read-only session, or
  /// `nil`.
  ///
  /// A read-only session refuses a prompt. With the composer of the host
  /// (``hostComposer``), a Send with a text payload goes to the closure of
  /// the host, as a typed message. With no composer of the host, nothing
  /// can take the text, so a Send with a text payload is not available.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - session: The session model of the scope.
  /// - Returns: ``readOnlySendReason`` for a Send Message or a Send Now with
  ///   a text payload in a read-only session with no composer of the host,
  ///   else `nil`.
  private func readOnlyReason(
    of verb: AgentCommandVerb, payload: CommandPayload?, in session: SessionModel
  ) -> String? {
    guard verb.sends, session.isReadOnly, hostComposer == nil,
      AgentCommandPayload.string(AgentCommandPayload.textKey, in: payload) != nil
    else { return nil }
    return Self.readOnlySendReason
  }

  /// The reason when a part of the view that `verb` needs is not in the
  /// scope, or `nil` when each part is there.
  ///
  /// The parts are the scroll anchors of the thread list, the store of the
  /// expanded items, the composer, and the navigation of the thread view.
  /// The check of the parts comes before the rule of the verb, so that the
  /// reason tells the part that is missing, and ``reason(for:in:)`` tells the
  /// reason of the rule only when each part is there.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - payload: The payload of the dispatch, or `nil`.
  /// - Returns: The reason, or `nil`.
  private func missingPartReason(of verb: AgentCommandVerb, payload: CommandPayload?) -> String? {
    switch verb {
    case .jumpToNext, .jumpToPrevious, .scrollToTop, .scrollToBottom:
      anchors == nil ? Self.listNotShownReason : nil
    case .toggleExpandAll, .toggleErrorDetails: expandedBlocks == nil ? Self.listNotShownReason : nil
    case .focusComposer, .insertMention, .leaveComposer: composer == nil ? Self.composerNotShownReason : nil
    case .send, .sendNow:
      composer == nil && AgentCommandPayload.string(AgentCommandPayload.textKey, in: payload) == nil
        ? Self.composerNotShownReason : nil
    case .goToParent, .openChild, .nextSibling, .previousSibling, .jumpToSession:
      navigation == nil ? Self.noNavigationReason : nil
    case .findNextHit, .findPreviousHit, .clearSearchHits:
      transcriptSearch == nil ? Self.listNotShownReason : nil
    case .showContextUse: contextUse.hasAnchor ? nil : Self.gaugeNotShownReason
    case .cancel, .approvePending, .approveAlways, .approveAndSwitchToAuto, .rejectPending, .rejectAlways,
      .previousRequest, .nextRequest, .copyThread, .exportMarkdown, .forkFromHere, .copyMessage, .copyCodeBlock,
      .copyToolCall, .copyRequest, .copySessionTitle:
      nil
    }
  }

  /// The reason when the host, or the item that the host acts on, stops
  /// `verb`, or `nil` when nothing stops it.
  ///
  /// ``AgentCommandVerb/forkFromHere`` needs the fork action of the host.
  /// The reason of the host comes first, then a message of the payload with
  /// no `MessageId` (``ForkFromHereAction/unavailableReason(for:)``). The
  /// other verbs run no action of the host.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - session: The session model of the scope.
  /// - Returns: The reason, or `nil`.
  private func hostReason(
    of verb: AgentCommandVerb, payload: CommandPayload?, in session: SessionModel
  ) -> String? {
    guard verb == .forkFromHere else { return nil }
    guard let forkFromHere else { return Self.noForkActionReason }
    return forkFromHere.unavailableReason(for: messageEntry(payload: payload, in: session))
  }

  /// The reason when the rule of `verb` stops it in `session`.
  ///
  /// Scroll to Top has two rules: the thread has items, and the list shows
  /// an item. Each rule has its own reason: ``noItemsReason`` for a thread
  /// with no items, and ``reason(for:)`` for a thread whose entries the host
  /// hides. Send Now has two rules too: a turn runs, and the message is not
  /// empty. ``noTurnReason`` is the reason while no turn runs. Each other
  /// verb has one reason, ``reason(for:)``.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - session: The session model of the scope.
  /// - Returns: The reason.
  private static func reason(for verb: AgentCommandVerb, in session: SessionModel) -> String {
    switch verb {
    case .scrollToTop where session.transcript.isEmpty: noItemsReason
    case .sendNow where !isActive(session.agentState): noTurnReason
    case .approveAlways where session.pendingPermissions.isEmpty,
      .rejectAlways where session.pendingPermissions.isEmpty:
      reason(for: .approvePending)
    case .approveAndSwitchToAuto where autoModeOption(of: session) == nil: noAutoModeReason
    default: reason(for: verb)
    }
  }

  /// The reason when no turn of the agent runs, so Send Now has nothing to
  /// send into.
  private static var noTurnReason: String {
    String(localized: "No turn of the agent is running.", bundle: .module)
  }

  /// The reason when the session cannot switch to auto mode.
  private static var noAutoModeReason: String {
    String(localized: "The session cannot switch to Auto Mode.", bundle: .module)
  }

  /// The reason when the thread has no items.
  private static var noItemsReason: String {
    String(localized: "The thread has no items.", bundle: .module)
  }

  /// The reason when the host gave no fork action.
  private static var noForkActionReason: String {
    String(localized: "The host cannot fork a session.", bundle: .module)
  }

  /// The reason when the thread list is not in the scope.
  private static var listNotShownReason: String {
    String(localized: "The thread list is not shown.", bundle: .module)
  }

  /// The reason when no context gauge item of the status bar shows.
  private static var gaugeNotShownReason: String {
    String(localized: "The context gauge is not shown.", bundle: .module)
  }

  /// The reason when the editor of the composer does not have the focus, so
  /// Leave Composer has no editor to leave.
  private static var composerNotFocusedReason: String {
    String(localized: "The composer does not have the focus.", bundle: .module)
  }

  /// The reason when the composer is not in the scope.
  private static var composerNotShownReason: String {
    String(localized: "The composer is not shown.", bundle: .module)
  }

  /// The reason when Send has a text payload in a read-only session with no
  /// composer of the host: the session cannot get a prompt.
  static var readOnlySendReason: String {
    String(localized: "This session is read-only.", bundle: .module)
  }

  /// The reason when the thread view gave no navigation to the scope.
  private static var noNavigationReason: String {
    String(localized: "The thread view cannot show other sessions.", bundle: .module)
  }

  /// Tells if `verb` can run now on `session`.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - origin: The invocation path of the command, or `nil`.
  ///   - session: The session model of the scope.
  /// - Returns: `true` when the verb can run.
  private func isAvailable(
    _ verb: AgentCommandVerb, payload: CommandPayload?, at origin: FocusPath?, in session: SessionModel
  ) -> Bool {
    switch verb {
    case .send: canSend(payload: payload)
    case .sendNow: Self.isActive(session.agentState) && canSend(payload: payload)
    case .cancel: Self.canCancel(session)
    case .approvePending, .approveAlways, .rejectPending, .rejectAlways: answer(payload: payload, by: verb) != nil
    case .approveAndSwitchToAuto:
      answer(payload: payload, by: verb) != nil && Self.autoModeOption(of: session) != nil
    case .previousRequest: DeckSource.session(session).layout.previous != nil
    case .nextRequest: DeckSource.session(session).layout.next != nil
    case .jumpToNext: promptJump(forward: true, from: origin) != nil
    case .jumpToPrevious: promptJump(forward: false, from: origin) != nil
    case .copyThread: ThreadExporter.hasMessageText(in: session.transcript)
    case .exportMarkdown: SessionMarkdownExport.hasHistory(session)
    case .forkFromHere: forkRequest(payload: payload, in: session) != nil
    case .copyMessage: messageMarkdown(payload: payload, in: session)?.isEmpty == false
    case .copyCodeBlock: AgentCommandPayload.string(AgentCommandPayload.codeKey, in: payload) != nil
    case .copyToolCall, .copyRequest, .copySessionTitle: itemCopyText(of: verb, payload: payload, in: session) != nil
    case .toggleErrorDetails: errorEntry(payload: payload, in: session) != nil
    case .toggleExpandAll, .scrollToBottom: !session.transcript.isEmpty
    case .scrollToTop: topRowKey(in: session) != nil
    case .focusComposer: true
    case .leaveComposer: composer?.isEditing() == true
    case .insertMention: !session.isClosed
    case .goToParent, .openChild, .nextSibling, .previousSibling, .jumpToSession:
      canNavigate(verb, payload: payload, in: session)
    case .findNextHit, .findPreviousHit, .clearSearchHits: hasSearchHits
    // The gauge is on by default, so its popover opens also before the
    // first `usage` update, and shows that no tokens are used.
    case .showContextUse: true
    }
  }

  /// The text that tells the user why the rule of `verb` stops it, when
  /// each part of the view that the verb needs is in the scope.
  ///
  /// Each reason is true for each case that the rule of the verb stops. A
  /// part that is missing has its own reason (`missingPartReason(of:payload:)`).
  /// For Scroll to Top in a thread with no items, ``reason(for:in:)`` gives
  /// the reason of that rule.
  ///
  /// - Parameter verb: The verb.
  /// - Returns: The reason.
  static func reason(for verb: AgentCommandVerb) -> String {
    switch verb {
    case .send, .sendNow: String(localized: "The message is empty.", bundle: .module)
    case .cancel: String(localized: "The agent has no work to stop.", bundle: .module)
    case .approvePending, .rejectPending, .approveAndSwitchToAuto:
      String(localized: "No request waits for an answer.", bundle: .module)
    case .approveAlways, .rejectAlways:
      String(localized: "The request has no Always answer.", bundle: .module)
    case .previousRequest:
      String(localized: "No request is before the front request.", bundle: .module)
    case .nextRequest: String(localized: "No request is after the front request.", bundle: .module)
    case .jumpToNext: String(localized: "No prompt is below.", bundle: .module)
    case .jumpToPrevious: String(localized: "No prompt is above.", bundle: .module)
    case .copyThread: String(localized: "The thread has no messages.", bundle: .module)
    case .exportMarkdown: SessionMarkdownExport.noHistoryReason
    case .forkFromHere: String(localized: "No message is selected.", bundle: .module)
    case .copyMessage: String(localized: "The message has no text.", bundle: .module)
    case .copyCodeBlock: String(localized: "The caret is not in a code block.", bundle: .module)
    case .copyToolCall: String(localized: "No tool call is selected.", bundle: .module)
    case .copyRequest: String(localized: "No request is selected.", bundle: .module)
    case .copySessionTitle: String(localized: "No session is selected in the path bar.", bundle: .module)
    case .toggleErrorDetails: String(localized: "No error row is selected.", bundle: .module)
    case .toggleExpandAll, .scrollToBottom: noItemsReason
    case .scrollToTop: String(localized: "The thread has no shown items.", bundle: .module)
    case .focusComposer: composerNotShownReason
    case .leaveComposer: composerNotFocusedReason
    case .insertMention: String(localized: "The session is closed.", bundle: .module)
    case .goToParent: String(localized: "This session has no parent.", bundle: .module)
    case .openChild: String(localized: "This session has no child.", bundle: .module)
    case .nextSibling: String(localized: "No session is after this session.", bundle: .module)
    case .previousSibling: String(localized: "No session is before this session.", bundle: .module)
    case .jumpToSession: String(localized: "No other session is in the tree.", bundle: .module)
    case .findNextHit, .findPreviousHit, .clearSearchHits:
      String(localized: "The thread has no search hits.", bundle: .module)
    case .showContextUse: Self.gaugeNotShownReason
    }
  }

  /// Tells if `state` is a state of foreground work.
  ///
  /// - Parameter state: The `agentState` of a session model, or `nil` when
  ///   the agent reported no state.
  /// - Returns: `true` for `.running` and `.requiresAction`. A state that
  ///   the kit does not know is not foreground work.
  static func isActive(_ state: StateUpdate?) -> Bool {
    switch state {
    case .running, .requiresAction: true
    case .idle, .unknown, nil: false
    }
  }

  /// Tells if the user can cancel the work of `session` now.
  ///
  /// This is the one cancel rule of the kit. ``AgentCommandVerb/cancel``
  /// (its keys Command-Period and Esc), the cancel closure that
  /// ``PromptInputView`` gives its editor, and the Stop button of
  /// ``DefaultPromptAccessory`` read it. The user can cancel
  /// while the `agentState` is `.running` or `.requiresAction`. The user can
  /// also cancel while the `agentState` is `.idle` and the session has a
  /// pending permission request or a pending elicitation: an agent can
  /// report idle while its questions wait for the user, and a cancel ends
  /// them. An idle session with no pending request
  /// cannot cancel, because other agents that use the kit report idle when
  /// no work of the session is open.
  ///
  /// The rule reads the model each time and keeps no copy. The state and
  /// the pending lists are observable, so a view that reads the rule
  /// updates when a request arrives or ends.
  ///
  /// - Parameter session: The session model.
  /// - Returns: `true` when a cancel can run.
  static func canCancel(_ session: SessionModel) -> Bool {
    // A child can cancel only when the client knows its state and its
    // capabilities offer a cancel.
    guard session.canCancel else { return false }
    guard !isActive(session.agentState) else { return true }
    guard case .idle = session.agentState else { return false }
    return hasPendingRequests(session)
  }

  /// Tells if a request of `session` waits for the answer of the user.
  ///
  /// ``StateBanner`` reads it too, to show the text of a request that waits
  /// while the agent reports idle.
  ///
  /// - Parameter session: The session model.
  /// - Returns: `true` when `pendingPermissions` or `pendingElicitations` is
  ///   not empty.
  static func hasPendingRequests(_ session: SessionModel) -> Bool {
    !session.pendingPermissions.isEmpty || !session.pendingElicitations.isEmpty
  }

  // MARK: - Run

  /// Runs `verb`.
  ///
  /// - Parameters:
  ///   - verb: The verb.
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - origin: The invocation path of the command, or `nil`. Previous and
  ///     Next Prompt start at the focused row on the path (``PromptJump``).
  /// - Returns: `true` when the verb ran.
  func run(_ verb: AgentCommandVerb, payload: CommandPayload?, at origin: FocusPath? = nil) -> Bool {
    guard let session, availability(of: verb, payload: payload, at: origin).isAvailable else {
      return false
    }
    switch verb {
    case .send, .sendNow: send(payload: payload, to: session)
    case .cancel: session.startCancel(reporting: requestStartReport)
    case .approvePending, .approveAlways, .rejectPending, .rejectAlways: respond(payload: payload, by: verb)
    case .approveAndSwitchToAuto: approveAndSwitchToAuto(payload: payload, in: session)
    case .previousRequest: DeckSource.session(session).bringToFront(neighbor: \.previous)
    case .nextRequest: DeckSource.session(session).bringToFront(neighbor: \.next)
    case .jumpToNext: jump(forward: true, from: origin)
    case .jumpToPrevious: jump(forward: false, from: origin)
    case .copyThread: pasteboard.copyText(Self.plainText(of: session))
    case .exportMarkdown:
      markdownExports.presentExport(of: session, agentName: connection?.agentName)
    case .forkFromHere:
      guard let forkFromHere, let request = forkRequest(payload: payload, in: session) else {
        return false
      }
      forkFromHere.perform(request)
    case .copyMessage: pasteboard.copyText(messageMarkdown(payload: payload, in: session) ?? "")
    case .copyCodeBlock:
      pasteboard.copyText(
        AgentCommandPayload.string(AgentCommandPayload.codeKey, in: payload) ?? "")
    case .copyToolCall, .copyRequest, .copySessionTitle:
      pasteboard.copyText(itemCopyText(of: verb, payload: payload, in: session) ?? "")
    case .toggleErrorDetails:
      guard let store = expandedBlocks, let entry = errorEntry(payload: payload, in: session) else { return false }
      store.toggle(entry: entry)
    case .toggleExpandAll: toggleExpandAll(session)
    case .scrollToTop: scrollToTop(in: session)
    case .scrollToBottom: anchors?.pinToBottom()
    case .focusComposer:
      cancelPromptFocus()
      return composer?.focus() ?? false
    case .leaveComposer: return composer?.leave() ?? false
    case .insertMention:
      guard let composer else { return false }
      cancelPromptFocus()
      _ = composer.focus()
      composer.insert(
        AgentCommandPayload.string(AgentCommandPayload.textKey, in: payload)
          ?? FileReferenceSource.trigger)
    case .goToParent: show(session.parent?.sessionId)
    case .openChild: show(childToShow(payload: payload, in: session)?.sessionId)
    case .nextSibling: show(sibling(offset: 1, of: session)?.sessionId)
    case .previousSibling: show(sibling(offset: -1, of: session)?.sessionId)
    case .jumpToSession: jumpToSession(payload: payload, in: session)
    case .findNextHit: transcriptSearch?.step(forward: true)
    case .findPreviousHit: transcriptSearch?.step(forward: false)
    case .clearSearchHits: transcriptSearch?.removeHits()
    case .showContextUse: contextUse.toggle()
    }
    return true
  }

  // MARK: - Sessions

  /// Tells if a session verb has a session to show.
  private func canNavigate(
    _ verb: AgentCommandVerb, payload: CommandPayload?, in session: SessionModel
  ) -> Bool {
    switch verb {
    case .goToParent: session.parent != nil
    case .openChild: childToShow(payload: payload, in: session) != nil
    case .nextSibling: sibling(offset: 1, of: session) != nil
    case .previousSibling: sibling(offset: -1, of: session) != nil
    default: !jumpEntries(of: session).isEmpty
    }
  }

  /// Asks the view to show a session.
  ///
  /// - Parameter id: The id of the session, or `nil` to show nothing.
  private func show(_ id: SessionId?) {
    guard let id else { return }
    navigation?.show(id)
  }

  /// The child that Open Child Session shows: the child of the payload, or
  /// the first child that is not closed.
  ///
  /// - Parameters:
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - session: The shown session.
  /// - Returns: The child, or `nil` when the session has none.
  private func childToShow(payload: CommandPayload?, in session: SessionModel) -> SessionModel? {
    if let raw = AgentCommandPayload.string(AgentCommandPayload.sessionKey, in: payload) {
      return session.children.first { $0.sessionId.rawValue == raw && !$0.isClosed }
    }
    return session.children.first { !$0.isClosed }
  }

  /// The sibling after or before a session, in announce order. The move does
  /// not wrap.
  ///
  /// - Parameters:
  ///   - offset: `1` for the next sibling, `-1` for the previous sibling.
  ///   - session: The shown session.
  /// - Returns: The sibling, or `nil` at the end of the siblings.
  private func sibling(offset: Int, of session: SessionModel) -> SessionPathEntry? {
    let siblings = session.siblingsIncludingSelf
    guard let index = siblings.firstIndex(where: { $0.sessionId == session.sessionId }),
      siblings.indices.contains(index + offset)
    else { return nil }
    return siblings[index + offset]
  }

  /// The sessions that Jump to Session lists: the descendants and the
  /// ancestors of the shown session, with the path of each.
  ///
  /// - Parameter session: The shown session.
  /// - Returns: The entries, the ancestors first.
  func jumpEntries(of session: SessionModel) -> [SessionPathEntry] {
    session.jumpEntries
  }

  /// Shows the session of the payload, or opens the list of the sessions.
  private func jumpToSession(payload: CommandPayload?, in session: SessionModel) {
    if let raw = AgentCommandPayload.string(AgentCommandPayload.sessionKey, in: payload) {
      if let found = jumpEntries(of: session).first(where: { $0.sessionId.rawValue == raw }) {
        navigation?.show(found.sessionId)
      }
    } else {
      navigation?.presentJump()
    }
  }

  // MARK: - Send and cancel

  /// Tells if a send can run.
  ///
  /// - Parameter payload: The payload of the dispatch, or `nil`.
  /// - Returns: `true` when no closure of the host runs, and the payload has
  ///   text that is not blank, or the payload has no text and the composer
  ///   can submit.
  private func canSend(payload: CommandPayload?) -> Bool {
    guard hostSubmission == nil else { return false }
    if let text = AgentCommandPayload.string(AgentCommandPayload.textKey, in: payload) {
      return !text.allSatisfy(\.isWhitespace)
    }
    return composer?.canSubmit() ?? false
  }

  /// Gives a submission of the composer to the closure of the host, with
  /// the one guard of the scope: while a closure of the host runs, the
  /// submission does not go to the host.
  ///
  /// The submit hook of the composer of a read-only thread calls this
  /// method (``ThreadComposerRouting``), and a Send with a text payload
  /// starts the same run. Thus a typed message and the command do the same
  /// thing (Testudo D108 and D100), and the host gets one prompt at a time.
  ///
  /// - Parameters:
  ///   - submission: The prompt that the user submits.
  ///   - route: The composer of the host.
  /// - Returns: The result of the route, or ``ComposerSubmitResult/cancel``
  ///   while a closure of the host runs, so the composer keeps its text.
  func submitToHost(
    _ submission: ComposerSubmission, through route: ThreadComposerRoute
  ) async -> ComposerSubmitResult {
    guard hostSubmission == nil else { return .cancel }
    return await startHostSubmission(submission, through: route).value
  }

  /// Starts the run of the closure of the host for a submission, and keeps
  /// it in ``hostSubmission`` until the closure returns.
  ///
  /// - Parameters:
  ///   - submission: The prompt that the user submits.
  ///   - route: The composer of the host.
  /// - Returns: The run.
  private func startHostSubmission(
    _ submission: ComposerSubmission, through route: ThreadComposerRoute
  ) -> Task<ComposerSubmitResult, Never> {
    let run = Task {
      let result = await route.submit(submission)
      hostSubmission = nil
      return result
    }
    hostSubmission = run
    return run
  }

  /// Returns when the last submit of the composer that Send started has
  /// ended: the submit hook of the host returned, and the composer did what
  /// its result tells. The call awaits the run of the submit, with no clock.
  func finishComposerSubmit() async {
    await composerSubmission?.value
  }

  /// Returns when the run of the closure of the host that a Send or a
  /// submit started has ended, or at once when no run of the host runs. A
  /// test awaits it as the event that ends a wait for the host, with no
  /// clock.
  func finishHostSubmission() async {
    _ = await hostSubmission?.value
  }

  /// Sends the text of the payload, or submits the composer.
  ///
  /// The session model gets the text as `session/prompt` at once. In a
  /// read-only session, the text goes to the closure of the host
  /// (``hostComposer``) in place of the session, as a typed message.
  ///
  /// - Parameters:
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - session: The session model of the scope.
  private func send(payload: CommandPayload?, to session: SessionModel) {
    guard let text = AgentCommandPayload.string(AgentCommandPayload.textKey, in: payload) else {
      composerSubmission = composer?.submit()
      return
    }
    if session.isReadOnly, let hostComposer {
      _ = startHostSubmission(
        ComposerSubmission(AttributedString(text), fileRoot: nil), through: hostComposer)
      return
    }
    session.startPrompt(text: text, reporting: requestStartReport)
  }

  // MARK: - Permission

  /// A pending permission request of the session model, and one of its ACP
  /// options.
  private struct PermissionAnswer {
    /// The local id of the pending request.
    let id: PendingPermissionRequest.ID

    /// The option that the answer selects.
    let option: FoundationModelsACP.PermissionOption
  }

  /// The request and the option that an answer verb selects.
  ///
  /// With no request key in the payload, the answer is for the front request
  /// when it is a permission request, else for the first pending request.
  /// With no option key, the answer selects the first option of the kind of
  /// the verb (``AgentCommandVerb/permissionKind``). The request key of a
  /// session model is the `uuidString` of the local id of the pending
  /// request, and the option key is the `optionId`.
  ///
  /// - Parameters:
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - verb: The answer verb.
  /// - Returns: The answer, or `nil` when there is none.
  private func answer(payload: CommandPayload?, by verb: AgentCommandVerb) -> PermissionAnswer? {
    guard let session, let kind = verb.permissionKind else { return nil }
    let requestID = AgentCommandPayload.string(AgentCommandPayload.requestKey, in: payload)
    let optionID = AgentCommandPayload.string(AgentCommandPayload.optionKey, in: payload)
    return Self.answer(in: session, requestID: requestID, optionID: optionID, kind: kind)
  }

  /// The answer to a pending request of a session model.
  ///
  /// - Parameters:
  ///   - session: The session model.
  ///   - requestID: The `uuidString` of the local id of the request, or
  ///     `nil` for the front request when it is a permission request, else
  ///     for the first one.
  ///   - optionID: The `optionId` of the option, or `nil` for the first
  ///     option of `kind`. A named option must be on the side of `kind`: a
  ///     reject option for a reject kind, and an allow option or an option of
  ///     a kind that the kit does not know for an allow kind, as in
  ///     ``PermissionView``.
  ///   - kind: The kind of the option that the verb selects.
  /// - Returns: The answer, or `nil` when there is none.
  private static func answer(
    in session: SessionModel, requestID: String?, optionID: String?, kind: PermissionOptionKind
  ) -> PermissionAnswer? {
    let id = requestID ?? frontPermissionID(of: session)
    guard let pending = select(session.pendingPermissions, id: id, key: \.id.uuidString) else {
      return nil
    }
    let rejects = PermissionPresentation.isReject(kind: kind)
    let options = pending.request.options.filter {
      optionID == nil ? $0.kind == kind : PermissionPresentation.isReject(kind: $0.kind) == rejects
    }
    return select(options, id: optionID, key: \.optionId.rawValue).map {
      PermissionAnswer(id: pending.id, option: $0)
    }
  }

  /// The `mode` config option that Approve and Switch to Auto Mode sets in
  /// `session`, or `nil` when the session cannot switch to auto mode.
  ///
  /// - Parameter session: The session model.
  /// - Returns: The option of ``PermissionPresentation/autoModeOption(in:)``.
  private static func autoModeOption(of session: SessionModel) -> SessionConfigOption? {
    PermissionPresentation.autoModeOption(in: session.configOptions ?? [])
  }

  /// The raw identifier of the front request of a session model, when the
  /// front request is a permission request.
  ///
  /// - Parameter session: The session model.
  /// - Returns: The `uuidString` of the local id of the front request, or
  ///   `nil` when the front request is an elicitation or no request waits.
  private static func frontPermissionID(of session: SessionModel) -> String? {
    guard case .permission(let permission) = session.frontRequest else { return nil }
    return permission.id.uuidString
  }

  /// The item whose key is `id`, or the first item when there is no `id`.
  ///
  /// - Parameters:
  ///   - items: The items, in order.
  ///   - id: The key to find, or `nil` for the first item.
  ///   - key: Gives the key of an item.
  /// - Returns: The item, or `nil` when no item has the key.
  private static func select<Item>(_ items: [Item], id: String?, key: (Item) -> String) -> Item? {
    guard let id else { return items.first }
    return items.first { key($0) == id }
  }

  /// Sends the answer that the verb and the payload select.
  ///
  /// The session model gets `selectPermission(_:option:)`, and a comment of
  /// the payload goes out as the next prompt
  /// (`SessionModel.answerPermission(_:option:comment:reporting:)`), with
  /// ``requestStartReport``.
  ///
  /// - Parameters:
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - verb: The answer verb.
  private func respond(payload: CommandPayload?, by verb: AgentCommandVerb) {
    guard let session, let answer = answer(payload: payload, by: verb) else { return }
    let comment = AgentCommandPayload.string(AgentCommandPayload.commentKey, in: payload)
    session.answerPermission(
      answer.id, option: answer.option.optionId, comment: comment, reporting: requestStartReport)
  }

  /// Approve and Switch to Auto Mode: selects the `allow_once` option of the
  /// request, and then sets the `mode` config option to auto mode
  /// (``PermissionPresentation/autoModeValue``). This is the order of
  /// `Docs/decisions/permission-ux.md`. Both requests start in this step,
  /// with ``requestStartReport``.
  ///
  /// - Parameters:
  ///   - payload: The payload of the dispatch, or `nil`.
  ///   - session: The session model of the scope.
  private func approveAndSwitchToAuto(payload: CommandPayload?, in session: SessionModel) {
    guard let answer = answer(payload: payload, by: .approveAndSwitchToAuto),
      let modeOption = Self.autoModeOption(of: session)
    else { return }
    session.startApproveAndSwitchToAuto(
      answer.id, option: answer.option.optionId, modeOption: modeOption, reporting: requestStartReport)
  }

  // MARK: - Jump

  /// The jump of Previous or Next Prompt from `origin` (``PromptJump``).
  ///
  /// The jump starts at the focused row on `origin`. With no row on
  /// `origin`, it starts at the first row in view.
  ///
  /// The read of the rows in view is not tracked
  /// (``ScrollAnchorManager/untrackedVisibleIDs``): the availability of the
  /// jumps reads this target, and the menu-bar mirror of EditorKit
  /// evaluates the availability in its body. A tracked read builds the
  /// whole menu bar again at each change of the rows in view (card
  /// ^xvc9wg2).
  ///
  /// - Parameters:
  ///   - forward: `true` for the next prompt, `false` for the previous
  ///     prompt.
  ///   - origin: The invocation path of the command, or `nil`.
  /// - Returns: The jump, or `nil` when there is no prompt in that direction.
  private func promptJump(forward: Bool, from origin: FocusPath?) -> PromptJump? {
    guard let session else { return nil }
    return PromptJump(
      forward: forward, from: origin, visibleRowKeys: anchors?.untrackedVisibleIDs ?? [],
      in: session.transcript)
  }

  /// Scrolls the list to the next or the previous prompt, and gives the
  /// focus to the prompt row when the jump started at a focused row.
  ///
  /// The focus move waits until the lazy list made the prompt row, and it
  /// keeps a focus that the user moved in the wait
  /// (``PromptJump/FocusMover/focus(_:from:)``). A newer jump cancels the
  /// move of an older jump, so the newest jump wins.
  ///
  /// - Parameters:
  ///   - forward: `true` for the next prompt, `false` for the previous
  ///     prompt.
  ///   - origin: The invocation path of the command, or `nil`.
  private func jump(forward: Bool, from origin: FocusPath?) {
    guard let anchors, let jump = promptJump(forward: forward, from: origin) else { return }
    anchors.noteJump(to: jump.rowKey)
    anchors.onScroll(.item(jump.rowKey))
    cancelPromptFocus()
    guard let path = jump.focusPath, let origin, let mover = promptFocusMover ?? livePromptFocusMover else {
      return
    }
    promptFocus = Task { await mover.focus(path, from: origin) }
  }

  /// The live steps of the focus move of a jump, or `nil` when the scope has
  /// no command system.
  private var livePromptFocusMover: PromptJump.FocusMover? {
    system.map { PromptJump.FocusMover.live(geometry: $0.geometry, window: window) }
  }

  /// Cancels the focus move of the newest jump to a prompt, so a late move
  /// does not take the focus from the user.
  private func cancelPromptFocus() {
    promptFocus?.cancel()
    promptFocus = nil
  }

  // MARK: - Scroll to Top

  /// The row key of the item that Scroll to Top goes to, or `nil` when the
  /// thread has no items or the list shows no item.
  ///
  /// The item is the first item that the list loaded
  /// (``ScrollAnchorManager/firstLoadedItemID``). Scroll to Top does not
  /// load the earlier items that Load Earlier did not load. When the list
  /// reported its first loaded item, the value is that item with no other
  /// choice: a list that shows no item, such as when the host hides each
  /// entry, gives `nil`, and the verb is not available. A jump to a hidden
  /// entry moves nothing, and keeps an anchor that stops the list from
  /// following the bottom. A list that reported no first loaded item, such
  /// as a list of the host, shows each item, so the item is the first item
  /// of the transcript.
  ///
  /// - Parameter session: The session model of the scope.
  /// - Returns: The row key, or `nil`.
  private func topRowKey(in session: SessionModel) -> String? {
    guard !session.transcript.isEmpty else { return nil }
    if let anchors, anchors.reportsFirstLoadedItem {
      return anchors.firstLoadedItemID
    }
    return session.transcript.first?.rowKey
  }

  /// Scrolls the list to the first loaded item, as a jump to that item.
  ///
  /// The focus stays where it is, as for Scroll to Bottom. The manager keeps
  /// the item as its anchor, and the rows in view are that item until the
  /// list reports its rows (``ScrollAnchorManager/noteJump(to:)``). While
  /// the list cannot move up (``ScrollAnchorManager/isAtTopEdge``), the run
  /// does not jump: the list does not move, so no report clears the anchor.
  ///
  /// - Parameter session: The session model of the scope.
  private func scrollToTop(in session: SessionModel) {
    guard let anchors, !anchors.isAtTopEdge, let rowKey = topRowKey(in: session) else { return }
    anchors.noteJump(to: rowKey)
    anchors.onScroll(.item(rowKey))
  }

  // MARK: - Expand

  /// Expands each row, or collapses each row when all rows are expanded.
  ///
  /// Each entry goes to the store in the entry form. An entry with no
  /// decision reads the ``ExpandedBlocksStore/defaultExpanded`` policy.
  ///
  /// - Parameter session: The session model of the scope.
  private func toggleExpandAll(_ session: SessionModel) {
    guard let store = expandedBlocks else { return }
    let expandsAll = !Self.isEachRowExpanded(of: session, in: store)
    for entry in session.transcript {
      if expandsAll { store.expand(entry: entry) } else { store.collapse(entry: entry) }
    }
  }

  // MARK: - Copy

  /// The message entries of the transcript of a session model as plain text,
  /// in transcript order.
  ///
  /// Each `UserMessageEntry` and `AgentMessageEntry` gives one section: a
  /// role line, then the text blocks that are for the user. The entries come
  /// from ``ThreadExporter/messageTexts(in:)``, so the adjacent text chunks
  /// of an entry join as the view shows them. A blank line separates two
  /// sections. The text omits the other entries.
  ///
  /// - Parameter session: The session model.
  /// - Returns: The text, or an empty string when the transcript has no
  ///   message text.
  static func plainText(of session: SessionModel) -> String {
    #if DEBUG
      BodyEvaluationCounter.note(plainTextCounterKey(for: session))
    #endif
    return plainText(
      of: ThreadExporter.messageTexts(in: session.transcript), templates: .bundled,
      locale: .autoupdatingCurrent)
  }

  /// The prefix of the counter key of the copy text renders.
  private static let plainTextCounterPrefix = "copy-thread-text-"

  /// The ``BodyEvaluationCounter`` key of the renders of the copy text of a
  /// session model (``plainText(of:)``). Thus a test can count the renders.
  ///
  /// - Parameter session: The session model.
  /// - Returns: The key.
  static func plainTextCounterKey(for session: SessionModel) -> String {
    BodyEvaluationKey.make(prefix: plainTextCounterPrefix, object: session)
  }

  /// The copy text of some messages: the `copy-text` template over the
  /// ``ThreadExporter/sections(of:heading:)`` of the messages, whose heading
  /// is the ``roleLine(of:locale:)`` of each message.
  ///
  /// - Parameters:
  ///   - messages: The messages, in transcript order.
  ///   - templates: The templates of the text.
  ///   - locale: The locale of the role lines.
  /// - Returns: The text, or an empty string when `messages` is empty.
  static func plainText(
    of messages: [ThreadExporter.MessageText], templates: TextTemplates, locale: Locale
  ) -> String {
    templates.render(
      .copyText, model: ThreadExporter.sections(of: messages) { roleLine(of: $0, locale: locale) })
  }

  /// The role line of a message in the copy text: the name of its sender,
  /// as one catalog string.
  ///
  /// - Parameters:
  ///   - role: The sender of the message.
  ///   - locale: The locale of the line.
  /// - Returns: `User:` or `Assistant:`.
  private static func roleLine(of role: MessageRole, locale: Locale) -> String {
    let sender = ThreadExporter.senderName(of: role, locale: locale)
    return String(
      localized: "copy-text.role-line", defaultValue: "\(sender):", bundle: .module, locale: locale,
      comment: "The first line of a message in the copied text of a thread: the name of its sender."
    )
  }
}

extension EnvironmentValues {
  /// The target of the nearest ``AgentCommandScope``, or `nil` out of the
  /// scope of a session.
  ///
  /// The scope of a connection (``AgentConnectionScope``) writes no target,
  /// so the value is `nil` in it.
  @Entry var agentCommandTarget: AgentCommandTarget? = nil

  /// The focus segment of the nearest agent command scope, or `nil` out of
  /// one.
  ///
  /// The nearest agent command scope is the scope of a session
  /// (``AgentCommandScope``, segment `agentThread:<sessionId>`) or the scope
  /// of a connection (``AgentConnectionScope``, segment
  /// `agentConnection:<id>`). In the scope of a connection, the target
  /// (`\.agentCommandTarget`) is `nil`, because the scope has no session.
  ///
  /// The scope of a session writes this value in its body, before its mount
  /// gives the model to the target, so that a scope below can see at once
  /// that it is in a scope for the same model.
  @Entry var agentCommandScopeSegment: FocusSegment? = nil
}
