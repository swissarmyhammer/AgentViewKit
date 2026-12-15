import AgentViewKitTestSupport
import EditorDiff
import EditorSwiftUI
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// Tests that the kit shows one SF Symbol for each concept, and that two
/// different concepts do not share a symbol.
///
/// Each test reads the symbol names from the views of the kit: the banners,
/// the stop reasons, the plan and its priorities, the MCP server status, the
/// diff, the command output, the message actions, the send state, the tool
/// rows, the error card, the time of an entry, the permission options, the
/// action buttons, the buttons that answer a request, the steps through a
/// history and the empty states of a conversation.
@Suite @MainActor struct SymbolConceptTests {
  /// The meaning of a symbol. Each concept must have one symbol, and each
  /// symbol must have one concept.
  enum Concept: String {
    case pending, inProgress, completed, error, cancelled, unknown, warning, information
    case read, edit, delete, move, search, terminal, reasoning, web, switchMode, tool
    case copy, copyThread, save, reload, fork
    case addedFile, deletedFile, modifiedFile, renamedFile, copiedFile
    case userAction, maxTokens, maxTurnRequests, refusal
    case truncated, repeated, reasoningLimit, noOutput, stalled
    case closed, replaying, disconnected, signal
    case highPriority, mediumPriority, lowPriority
    case time
    case accept, acceptAlways, reject, rejectAlways
    case details, loadMore, showAll, signIn, signOut, suggestion
    case send, dismiss, open, sendToChat, openSideQuestion, rejectWithComment
    case usage, usageFull
    case back, forward, conversation
    case scrollToTop, scrollToBottom, loadEarlier
  }

  /// One place of the kit that shows a symbol.
  struct Use: CustomStringConvertible {
    /// The meaning of the symbol at this place.
    let concept: Concept
    /// The name of the place, for the failure text.
    let place: String
    /// The SF Symbol name that the place shows.
    let name: String

    var description: String { "\(place) (\(concept.rawValue)): \(name)" }
  }

  /// A failure for the connection banner.
  struct ReadFailure: Error {}

  // MARK: - The uses

  /// The symbols of the tool rows: each kind and each status.
  static func toolUses() -> [Use] {
    let kinds: [(FoundationModelsACP.ToolKind, Concept)] = [
      (.read, .read), (.edit, .edit), (.delete, .delete), (.move, .move), (.search, .search),
      (.execute, .terminal), (.think, .reasoning), (.fetch, .web), (.switchMode, .switchMode),
      (.other, .tool), (.unknown("custom_kind"), .unknown),
    ]
    let statuses: [(FoundationModelsACP.ToolCallStatus, Concept)] = [
      (.pending, .pending), (.inProgress, .inProgress), (.completed, .completed), (.failed, .error),
      (.cancelled, .cancelled), (.unknown(ToolStatusSymbol.lostWireValue), .warning),
      (.unknown("custom_status"), .unknown),
    ]
    return kinds.map { Use(concept: $1, place: "tool kind \($0)", name: EditorSymbol.tool(.init($0)).systemImage) }
      + statuses.map { Use(concept: $1, place: "tool status \($0)", name: EditorSymbol.status(.init($0)).systemImage) }
  }

  /// The symbols of the agent state banner: each state and each ACP stop
  /// reason.
  static func stateBannerUses() throws -> [Use] {
    let states: [(String, Concept)] = [
      (#"{"state": "running"}"#, .inProgress),
      (#"{"state": "requires_action"}"#, .userAction),
      (#"{"state": "idle"}"#, .completed),
      (#"{"state": "idle", "stopReason": "end_turn"}"#, .completed),
      (#"{"state": "idle", "stopReason": "cancelled"}"#, .cancelled),
      (#"{"state": "idle", "stopReason": "max_tokens"}"#, .maxTokens),
      (#"{"state": "idle", "stopReason": "max_turn_requests"}"#, .maxTurnRequests),
      (#"{"state": "idle", "stopReason": "refusal"}"#, .refusal),
      (#"{"state": "idle", "stopReason": "error"}"#, .error),
      (#"{"state": "custom_state"}"#, .unknown),
    ]
    return try states.map { json, concept in
      let message = StateBanner.message(for: try StateBannerStopReasonTests.decodeState(json))
      return Use(concept: concept, place: "state banner \(message.identifier)", name: message.symbolName)
    }
  }

  /// The symbols of the extension stop reasons, and of a stop reason that
  /// the kit does not know.
  static func stopReasonUses() -> [Use] {
    let reasons: [(String, Concept)] = [
      ("_truncated", .truncated), ("_ended_in_reasoning", .reasoning), ("_repeated", .repeated),
      ("_reasoning_limit", .reasoningLimit), ("_error", .error), ("_no_output", .noOutput),
      ("_stalled", .stalled), ("_custom", .unknown),
    ]
    return reasons.map { wireValue, concept in
      let message = StateBanner.message(forUnknownStopReason: wireValue)
      return Use(concept: concept, place: "stop reason \(wireValue)", name: message.symbolName)
    }
  }

  /// The symbols of the other banners: the notices, the notice of a withdrawn
  /// request, the Dismiss button of a notice, the connection and the session
  /// stream.
  static func otherBannerUses() -> [Use] {
    let severities: [(NoticeSeverity, Concept)] = [
      (.info, .information), (.warning, .warning), (.error, .error), (.unknown("custom"), .unknown),
    ]
    let connection: [(ConnectionState, Concept)] = [(.disconnected, .disconnected), (.failed(ReadFailure()), .error)]
    let stream: [(StatusBar.Message, Concept)] = [
      (SessionStreamBanner.closedMessage, .closed), (SessionStreamBanner.replayingMessage, .replaying),
      (SessionStreamBanner.missedUpdatesMessage, .warning),
      (
        SessionStreamBanner.makeReloadFailedMessage(errorDescription: StatusBarColorTests.reloadErrorDescription),
        .error
      ),
    ]
    let notices = [
      Use(
        concept: .information, place: "withdrawn request notice",
        name: NoticeBanner.symbolName(for: WithdrawnNoticeRow.severity)),
      Use(
        concept: .dismiss, place: "notice Dismiss",
        name: StatusBar.Action.makeDismiss(identifier: "", perform: {}).systemImage ?? ""),
    ]
    return severities.map { Use(concept: $1, place: "notice \($0)", name: NoticeBanner.symbolName(for: $0)) }
      + notices
      + connection.compactMap { state, concept in
        AgentConnectionBanner.makeMessage(for: state).map {
          Use(concept: concept, place: "connection \($0.identifier)", name: $0.symbolName)
        }
      }
      + stream.map { Use(concept: $1, place: "session stream \($0.identifier)", name: $0.symbolName) }
  }

  /// The symbols of the status of a plan entry.
  static func planUses() -> [Use] {
    let statuses: [(FoundationModelsACP.PlanEntryStatus, Concept)] = [
      (.pending, .pending), (.inProgress, .inProgress), (.completed, .completed), (.cancelled, .cancelled),
      (.unknown("custom_status"), .unknown),
    ]
    return statuses.map { Use(concept: $1, place: "plan \($0)", name: EditorSymbol.status(.init($0)).systemImage) }
  }

  /// The symbols of the priority of a plan entry.
  static func priorityUses() -> [Use] {
    let priorities: [(FoundationModelsACP.PlanEntryPriority, Concept)] = [
      (.high, .highPriority), (.medium, .mediumPriority), (.low, .lowPriority), (.unknown("urgent"), .unknown),
    ]
    return priorities.map { Use(concept: $1, place: "priority \($0)", name: TaskListView.prioritySymbol($0)) }
  }

  /// The symbols of the status of an MCP server.
  static func connectionStatusUses() -> [Use] {
    let statuses: [(MCPServerStatus, Concept)] = [
      (.notReported, .unknown), (.connecting, .inProgress), (.connected, .completed),
      (.failed(reason: nil), .error), (.closed, .disconnected),
    ]
    return statuses.map { Use(concept: $1, place: "MCP status \($0)", name: EditorStatus($0).systemImage) }
  }

  /// The symbols of the file operations of a diff.
  static func diffUses() -> [Use] {
    let operations: [(FileDiff.Operation, Concept)] = [
      (.add, .addedFile), (.delete, .deletedFile), (.modify, .modifiedFile),
      (.rename(from: "old.swift"), .renamedFile), (.copy(from: "old.swift"), .copiedFile),
      (.unknown("custom"), .unknown),
    ]
    return operations.map { Use(concept: $1, place: "diff \($0)", name: EditorSymbol.file(.init(diffOperation: $0)).systemImage) }
  }

  /// The symbols of the footer of a command output and of a terminal.
  static func commandOutputUses() -> [Use] {
    let outcomes: [(CommandOutputView.ExitOutcome, Concept)] = [(.success, .completed), (.failure, .error)]
    let exits: [(TerminalView.ExitSummary, Concept)] = [(.signal("SIGINT"), .signal), (.unknown, .unknown)]
    return outcomes.map {
      Use(concept: $1, place: "command output \($0)", name: $0.symbol.systemImage)
    }
      + exits.map { Use(concept: $1, place: "terminal exit \($0)", name: $0.symbolName) }
  }

  /// The symbols of the buttons of a message.
  static func messageActionUses() -> [Use] {
    let actions: [(MessageActions.Action, Concept)] = [
      (.copy, .copy), (.copyThread, .copyThread), (.export, .save), (.fork, .fork), (.retry, .reload),
      (.edit, .edit),
    ]
    return actions.map { Use(concept: $1, place: "message action \($0)", name: $0.systemImage) }
  }

  /// The symbols of the send state of a user message.
  static func sendStateUses() -> [Use] {
    let states: [(SendState, Concept)] = [(.pending, .pending), (.sent, .completed), (.failed, .error)]
    return states.map {
      Use(concept: $1, place: "send state \($0)", name: EditorSymbol.status(.init($0)).systemImage)
    }
  }

  /// The symbols of the error card and of the requests to the user.
  static func cardUses() -> [Use] {
    [
      Use(concept: .error, place: "error card", name: ErrorView.content(code: 1, message: "failed").symbolName),
      Use(concept: .userAction, place: "permission title", name: PermissionView.symbol),
      Use(concept: .tool, place: "permission tool call", name: PermissionView.toolCallSymbol),
      Use(concept: .terminal, place: "permission command", name: PermissionView.commandSymbol),
      Use(concept: .tool, place: "tool menu", name: ToolToggles.menuSymbolName),
      Use(concept: .completed, place: "answered tab", name: ElicitationLayout.answeredSymbol),
      Use(concept: .warning, place: "URL consent warning", name: ElicitationURLConsentView.warningSymbol),
      Use(concept: .time, place: "entry time", name: EntryTimingView.symbolName),
    ]
  }

  /// The symbols of the option buttons of a permission request: each kind.
  static func permissionOptionUses() -> [Use] {
    let kinds: [(PermissionOptionKind, Concept)] = [
      (.allowOnce, .accept), (.allowAlways, .acceptAlways), (.rejectOnce, .reject), (.rejectAlways, .rejectAlways),
      (.unknown("folder"), .unknown),
    ]
    return kinds.map { Use(concept: $1, place: "permission option \($0)", name: PermissionView.optionSymbol(for: $0)) }
  }

  /// The symbols of the action buttons that showed text only before: the
  /// terminal link, the hunk buttons, the banner buttons, Load More, Move
  /// to Trash, Show All, the buttons of the auth card and the suggestion
  /// chips.
  static func actionButtonUses() -> [Use] {
    [
      Use(concept: .terminal, place: "permission terminal link", name: PermissionView.terminalLinkSymbol),
      Use(concept: .accept, place: "hunk Accept", name: DiffView.acceptSymbol),
      Use(concept: .reject, place: "hunk Reject", name: DiffView.rejectSymbol),
      Use(concept: .reload, place: "banner Reload", name: StatusBar.Action.reload(identifier: "", isEnabled: true) {}.systemImage ?? ""),
      Use(concept: .details, place: "banner Show Error", name: StateBanner.showErrorSymbol),
      Use(concept: .loadMore, place: "session list Load More", name: SessionListView.loadMoreSymbol),
      Use(concept: .delete, place: "session list Move to Trash", name: SessionListView.moveToTrashSymbol.systemImage),
      Use(concept: .showAll, place: "output Show All", name: OutputCapRow.showAllSymbol),
      Use(concept: .signIn, place: "auth Sign In", name: AgentAuthView.symbol),
      Use(concept: .terminal, place: "auth Run", name: AgentAuthView.runSymbol),
      Use(concept: .reload, place: "auth Reconnect", name: AgentAuthView.reconnectSymbol),
      Use(concept: .signOut, place: "auth Sign Out", name: AgentAuthView.signOutSymbol),
      Use(concept: .suggestion, place: "suggestion chip", name: SuggestionsView.chipSymbol),
    ]
  }

  /// The symbols of the buttons of the elicitation form: Send Answer, Decline
  /// and Cancel.
  static func elicitationFormButtonUses() -> [Use] {
    [
      Use(concept: .accept, place: "elicitation Send Answer", name: ElicitationView.submitSymbol),
      Use(concept: .reject, place: "elicitation Decline", name: ElicitationView.declineSymbol),
      Use(concept: .dismiss, place: "elicitation Cancel", name: ElicitationView.cancelSymbol),
    ]
  }

  /// The symbols of the buttons of the URL consent card: Open in Browser,
  /// Retry, Decline and Cancel, and the symbol of the tool call status while
  /// the URL flow runs. The Cancel button of the waiting state uses the same
  /// symbol as the Cancel button before the press.
  static func urlConsentButtonUses() -> [Use] {
    [
      Use(concept: .open, place: "URL consent Open in Browser", name: ElicitationURLConsentView.openSymbol),
      Use(concept: .reload, place: "URL consent Retry", name: ElicitationURLConsentView.retrySymbol),
      Use(concept: .reject, place: "URL consent Decline", name: ElicitationURLConsentView.declineSymbol),
      Use(concept: .dismiss, place: "URL consent Cancel", name: ElicitationURLConsentView.cancelSymbol),
      Use(concept: .pending, place: "tool call URL waiting status", name: ToolCallView.urlWaitingSymbol),
    ]
  }

  /// The symbols of the buttons that answer a request and that showed text
  /// only before: Reject with Comment of the permission card, the switch to
  /// auto button, and the buttons of the elicitation cards.
  static func requestButtonUses() -> [Use] {
    [
      Use(
        concept: .rejectWithComment, place: "permission Reject with Comment",
        name: PermissionView.rejectWithCommentSymbol),
      Use(concept: .switchMode, place: "permission switch to auto", name: PermissionView.switchToAutoSymbol),
    ] + elicitationFormButtonUses() + urlConsentButtonUses()
  }

  /// The symbols of the usage ring: a ring that is not full, and a full
  /// ring.
  static func usageRingUses() -> [Use] {
    [
      Use(concept: .usage, place: "usage ring", name: UsageRingView.symbolName(numerator: 1, denominator: 2)),
      Use(concept: .usageFull, place: "full usage ring", name: UsageRingView.symbolName(numerator: 2, denominator: 2)),
    ]
  }

  /// The symbols of a step back or forward through a history: the Previous
  /// and Next buttons of the request deck, and the request and sibling
  /// session commands.
  static func historyUses() -> [Use] {
    [
      Use(concept: .back, place: "request deck Previous", name: RequestDeck.previousSymbol.systemImage),
      Use(concept: .forward, place: "request deck Next", name: RequestDeck.nextSymbol.systemImage),
      Use(concept: .back, place: "Previous Request command", name: AgentCommandVerb.previousRequest.icon),
      Use(concept: .forward, place: "Next Request command", name: AgentCommandVerb.nextRequest.icon),
      Use(concept: .back, place: "Previous Sibling Session command", name: AgentCommandVerb.previousSibling.icon),
      Use(concept: .forward, place: "Next Sibling Session command", name: AgentCommandVerb.nextSibling.icon),
    ]
  }

  /// The symbols of a conversation: the standard empty state of a thread and
  /// the empty state of a list of sessions.
  static func conversationUses() -> [Use] {
    [
      Use(concept: .conversation, place: "empty thread", name: ConversationEmptyContent.standard.systemImage ?? ""),
      Use(concept: .conversation, place: "empty session list", name: SessionListView.emptySymbol.systemImage),
      Use(concept: .conversation, place: "session Trash row", name: SessionTrashItem.symbol.systemImage),
    ]
  }

  /// The symbols of the buttons of the side card of `/btw`: Send to Chat,
  /// Open and Close, and the mark of a side question that needs input.
  static func sideCardUses() -> [Use] {
    let verbs: [(SideCardVerb, Concept)] = [
      (.sendSideCardToChat, .sendToChat), (.openSideCard, .openSideQuestion),
      (.closeSideCard, .dismiss),
    ]
    let needsInput = Use(
      concept: .userAction, place: "side card Needs input", name: SideQuestionCard.needsInputSymbol)
    return verbs.map { Use(concept: $1, place: "side card \($0)", name: $0.icon) } + [needsInput]
  }

  /// The symbols of the scrolls of the transcript: the Scroll to Top and
  /// Scroll to Bottom commands, the scroll-to-bottom pill, the Load Earlier
  /// row and the Send command, whose plain up arrow Scroll to Top must not
  /// share.
  static func scrollUses() -> [Use] {
    [
      Use(concept: .scrollToTop, place: "Scroll to Top command", name: AgentCommandVerb.scrollToTop.icon),
      Use(concept: .scrollToBottom, place: "Scroll to Bottom command", name: AgentCommandVerb.scrollToBottom.icon),
      Use(concept: .scrollToBottom, place: "scroll-to-bottom pill", name: ScrollToBottomPill.symbolName),
      Use(concept: .loadEarlier, place: "Load Earlier row", name: ConversationLayout.loadEarlierSymbolName),
      Use(concept: .send, place: "Send command", name: AgentCommandVerb.send.icon),
    ]
  }

  /// Each use that the tests read.
  static func allUses() throws -> [Use] {
    toolUses() + (try stateBannerUses()) + stopReasonUses() + otherBannerUses() + planUses() + priorityUses()
      + connectionStatusUses() + diffUses() + commandOutputUses() + messageActionUses() + sendStateUses() + cardUses()
      + permissionOptionUses() + actionButtonUses() + requestButtonUses() + usageRingUses() + historyUses()
      + conversationUses() + sideCardUses() + scrollUses()
  }

  // MARK: - The checks

  /// Groups the uses by `key`, and gives each group that has more than one
  /// distinct `value`.
  private static func mixedGroups<Key: Hashable, Value: Hashable>(
    of uses: [Use], by key: (Use) -> Key, value: (Use) -> Value
  ) -> [[Use]] {
    Dictionary(grouping: uses, by: key).values.filter { Set($0.map(value)).count > 1 }
  }

  // MARK: - The tests

  @Test func eachConceptShowsOneSymbol() throws {
    let mixed = Self.mixedGroups(of: try Self.allUses(), by: \.concept, value: \.name)

    #expect(mixed.isEmpty, "\(mixed)")
  }

  @Test func twoConceptsDoNotShareASymbol() throws {
    let shared = Self.mixedGroups(of: try Self.allUses(), by: \.name, value: \.concept)

    #expect(shared.isEmpty, "\(shared)")
  }

  @Test func theSwitchModeKindAndTheMaxTurnRequestsBannerShowDifferentSymbols() throws {
    let banner = StateBanner.message(
      for: try StateBannerStopReasonTests.idleUpdate(stopReason: "max_turn_requests"))

    #expect(EditorSymbol.tool(.switchMode).systemImage != banner.symbolName)
  }

  @Test func eachPlanPriorityShowsADifferentSymbol() {
    NameChecks.expectDistinctNames(Self.priorityUses().map(\.name))
  }

  @Test func eachPermissionOptionKindShowsADifferentSymbol() {
    NameChecks.expectDistinctNames(Self.permissionOptionUses().map(\.name))
  }

  @Test func eachButtonOfTheElicitationFormShowsADifferentSymbol() {
    NameChecks.expectDistinctNames(Self.elicitationFormButtonUses().map(\.name))
  }

  @Test func eachButtonOfTheURLConsentCardShowsADifferentSymbol() {
    NameChecks.expectDistinctNames(Self.urlConsentButtonUses().map(\.name))
  }

  /// The back, forward and conversation symbols are the action symbols of
  /// EditorKit's `EditorSymbol`, which Testudo shows for the same concepts.
  @Test func theHistoryAndConversationSymbolsAreTheActionsOfEditorKit() {
    let actions: [Concept: EditorSymbol.Action] = [.back: .back, .forward: .forward, .conversation: .conversation]
    let others = (Self.historyUses() + Self.conversationUses()).filter {
      $0.name != actions[$0.concept].map { EditorSymbol.action($0).systemImage }
    }

    #expect(others.isEmpty, "\(others)")
  }

  /// A production change that fails this test: Scroll to Top and Scroll to
  /// Bottom show arrows of two different looks, such as a circled up arrow
  /// and a plain down arrow.
  @Test func scrollToTopAndScrollToBottomShowAPairOfArrows() {
    let top = AgentCommandVerb.scrollToTop.icon
    let bottom = AgentCommandVerb.scrollToBottom.icon

    #expect(top.replacingOccurrences(of: "arrow.up", with: "arrow.down") == bottom)
    #expect(top != bottom)
  }

  @Test func eachMCPServerStatusShowsADifferentSymbol() {
    NameChecks.expectDistinctNames(Self.connectionStatusUses().map(\.name))
  }
}
