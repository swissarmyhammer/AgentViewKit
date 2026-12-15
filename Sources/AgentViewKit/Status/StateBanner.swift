import EditorStyle
import EditorSwiftUI
import EditorTheme
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// A bar that tells the user the state of the agent (plan.md §3.8 "Agent
/// state and stop reasons", §9 A). The bar is a ``StatusBar``. In content it
/// has no fill, and the content edge of the kit marks its edge
/// (`.inlineEdge(radius:)`). The bottom bar of a thread floats the bar over
/// the transcript, so there it is on the floating glass of the kit
/// (``StatusBarPlacement/floating``, TestudoApp D213).
///
/// ``init(session:onShowError:)`` binds the bar to a `SessionModel`. The
/// body reads `SessionModel.agentState` directly, and the bar shows one
/// message for each value: `.running`, `.idle` with its stop reason,
/// `.requiresAction`, and a general message for a state that the kit does not
/// know (`.unknown`). A new value replaces the message. While the model has
/// no state, the view is empty. A stop reason that the ACP standard does not
/// name shows the text from ``extensionStopReasonMessages``, or a general
/// text with the raw value (plan.md §3.8 "Agent state and stop reasons").
/// The stop reason `error` shows the `message` of the `error` object of the
/// idle state, when the agent gives one. The `message(for:)` function that
/// takes a `StateUpdate` gives the text of each value.
///
/// Each message names its severity: a failed turn is a failure, and each
/// other state is neutral. The message of a running agent tells of work that
/// goes on, so its symbol moves.
///
/// The body also reads the pending requests of the model. While the state is
/// `.idle` and a permission request or an elicitation waits for the user,
/// the bar shows the `.requiresAction` text, because an agent can report
/// idle while its requests wait.
///
/// The bar has the identifier ``bannerIdentifier``. The text of the bar has
/// the ``StatusBar/Message/identifier`` of its message.
///
/// The bar shows a Show Error button when the host gives an `onShowError`
/// closure and the transcript has an error. That error is the last
/// `ErrorEntry` in `SessionModel.transcript`; the kit keeps no error list.
/// The host uses the closure to move the conversation to the `ErrorView` of
/// that error.
///
/// The bar has two forms (``Form``). The ``Form/bar`` form is the full bar:
/// the title and the explanation. The ``Form/line`` form is one line of the
/// height of the accessory row of the composer: a capsule item on the
/// capsule glass of the status bar items with the symbol and the title,
/// truncated at its end, and the Show Error button as a round button. The explanation is the help tag of the line. The default
/// accessory row of the composer (``DefaultPromptAccessory``) shows the line
/// between the status bar items and the buttons at the end of the row (the
/// user, 2026-12-04).
public struct StateBanner: View {
  /// The form of a bar.
  public enum Form: Equatable, Sendable {
    /// The full bar: the title, the explanation below it, and the Show Error
    /// button with its text.
    case bar

    /// One line of the height of the accessory row of the composer: a capsule
    /// item on the capsule glass of the status bar items with the symbol and
    /// the title, truncated at its end, and the Show Error button as a round
    /// button. The explanation is the help tag of the line.
    case line
  }

  /// The accessibility identifier of the bar.
  public static let bannerIdentifier = "state-banner"

  /// The accessibility identifier of the Show Error button.
  public static let showErrorIdentifier = "state-banner-show-error"

  /// The symbol of the Show Error button.
  static let showErrorSymbol = AgentSymbol.details

  /// The session model whose `agentState` the bar shows.
  let session: SessionModel

  /// The host closure that shows an error entry of the transcript, or `nil`.
  let onShowError: ((TranscriptEntry.ID) -> Void)?

  /// The form of the bar.
  let form: Form

  /// Makes the bar of the agent state of a session model.
  ///
  /// - Parameters:
  ///   - session: The session model whose `agentState` the bar shows.
  ///   - form: The form of the bar. The default is ``Form/bar``.
  ///   - onShowError: The host closure that shows an error entry, or `nil`
  ///     for no Show Error button. It gets the identity of the last
  ///     `ErrorEntry` of the transcript.
  public init(session: SessionModel, form: Form = .bar, onShowError: ((TranscriptEntry.ID) -> Void)? = nil) {
    self.session = session
    self.form = form
    self.onShowError = onShowError
  }

  /// The text of the bar for an agent state of a session model.
  ///
  /// - Parameter state: The `agentState` of a session model.
  /// - Returns: The text. Each state has a text, and a state that the kit
  ///   does not know gives a general text with its wire value.
  public static func message(for state: StateUpdate) -> StatusBar.Message {
    switch state {
    case .running:
      runningMessage
    case .requiresAction:
      requiresActionMessage
    case .idle(let idle):
      message(forIdle: idle)
    case .unknown(let wireValue, _):
      StatusBar.Message(
        title: String(localized: "The agent reported an unknown state", bundle: .module),
        explanation: String(localized: "The agent sent the state \(wireValue).", bundle: .module),
        symbolName: ItemStatus.unknown.systemImage,
        identifier: "state-banner-state-unknown")
    }
  }

  /// The text of the bar for an agent state and the pending requests of its
  /// session.
  ///
  /// An agent can report idle while its requests wait for the user:
  /// FoundationModelsACPAgent never sends `requires_action`. Then the bar
  /// shows the text of `.requiresAction`, the text of a request that waits
  /// for the user. Each other case shows the text of ``message(for:)``, so
  /// the `.requiresAction` state of other agents keeps its text.
  ///
  /// - Parameters:
  ///   - state: The `agentState` of a session model.
  ///   - hasPendingRequests: Whether a permission request or an elicitation
  ///     of the session waits for the answer of the user.
  /// - Returns: The text.
  static func message(for state: StateUpdate, hasPendingRequests: Bool) -> StatusBar.Message {
    guard hasPendingRequests, case .idle = state else { return message(for: state) }
    return requiresActionMessage
  }

  /// The text of the bar for an idle agent.
  ///
  /// - Parameter idle: The idle state, with its optional stop reason and its
  ///   optional error object.
  /// - Returns: The text of the stop reason.
  private static func message(forIdle idle: IdleStateUpdate) -> StatusBar.Message {
    switch idle.stopReason {
    case nil:
      readyMessage
    case .endTurn:
      turnCompleteMessage
    case .cancelled:
      cancelledMessage
    case .maxTokens:
      maxTokensMessage
    case .maxTurnRequests:
      maxTurnRequestsMessage
    case .refusal:
      refusalMessage
    case .error:
      failedTurnMessage(error: idle.error)
    case .unknown(let wireValue):
      message(forUnknownStopReason: wireValue)
    }
  }

  public var body: some View {
    if let state = session.agentState {
      let message = Self.message(for: state, hasPendingRequests: AgentCommandTarget.hasPendingRequests(session))
      let showError = Self.makeShowErrorAction(in: session, onShowError)
      switch form {
      case .bar:
        bar(message, showError: showError)
      case .line:
        StateLine(message: message, showError: showError)
          .accessibilityIdentifier(Self.bannerIdentifier)
      }
    }
  }

  /// The bar of one message.
  ///
  /// - Parameters:
  ///   - message: The text of the bar.
  ///   - showError: The closure of the Show Error button, or `nil` for no
  ///     button.
  /// - Returns: The bar.
  private func bar(_ message: StatusBar.Message, showError: (@MainActor () -> Void)?) -> some View {
    StatusBar(
      message: message,
      action: showError.map {
        StatusBar.Action(
          title: String(localized: "Show Error", bundle: .module),
          systemImage: Self.showErrorSymbol,
          identifier: Self.showErrorIdentifier, isEnabled: true, perform: $0)
      }
    )
    .statusBarActionStyle(AgentStatusBarActionStyle())
    // In content, the bar has no glass surface, and the content scrolls
    // under it. A floating bar is on glass, and it declares the glass
    // surface inside this one (``StatusBarPlacement/floating``).
    .editorButtonSurface(.content)
    .accessibilityIdentifier(Self.bannerIdentifier)
  }

  /// Makes the closure of the Show Error button of a session model.
  ///
  /// - Parameters:
  ///   - session: The session model. The closure gives the last `ErrorEntry`
  ///     of its transcript.
  ///   - onShowError: The host closure, or `nil`.
  /// - Returns: The closure, or `nil` when the host gave no closure or the
  ///   transcript has no error entry.
  private static func makeShowErrorAction(
    in session: SessionModel, _ onShowError: ((TranscriptEntry.ID) -> Void)?
  ) -> (@MainActor () -> Void)? {
    guard let onShowError, let lastError = session.transcript.last(where: \.isError) else { return nil }
    let id = lastError.id
    return { onShowError(id) }
  }
}

extension StateBanner {
  /// The text for an agent that runs. The agent can run with no prompt open,
  /// for example for background work or a compaction.
  private static let runningMessage = StatusBar.Message(
    title: String(localized: "The agent is working", bundle: .module),
    explanation: "",
    symbolName: ItemStatus.inProgress.systemImage,
    identifier: "state-banner-running", isOngoing: true)

  /// The text for an idle agent that gave no stop reason: the title only,
  /// with no help text (Testudo, 2026-12-04).
  private static let readyMessage = StatusBar.Message(
    title: String(localized: "The agent is ready", bundle: .module),
    explanation: "",
    symbolName: ItemStatus.completed.systemImage,
    identifier: "state-banner-ready")

  /// The text for an idle state with the stop reason `end_turn`.
  private static let turnCompleteMessage = StatusBar.Message(
    title: String(localized: "The response is complete", bundle: .module),
    explanation: "",
    symbolName: ItemStatus.completed.systemImage,
    identifier: "state-banner-end-turn")

  /// The text for an idle state with the stop reason `cancelled`.
  private static let cancelledMessage = StatusBar.Message(
    title: String(localized: "The response was cancelled", bundle: .module),
    explanation: "",
    symbolName: ItemStatus.cancelled.systemImage,
    identifier: "state-banner-cancelled")

  /// The text for an agent that waits for the user: the `.requiresAction`
  /// state, or an idle state while a request of the session waits for the
  /// answer of the user.
  private static let requiresActionMessage = StatusBar.Message(
    title: String(localized: "The agent needs your input", bundle: .module),
    explanation: "",
    symbolName: AgentSymbol.userAction,
    identifier: "state-banner-requires-action")

  /// The text for an idle state with the stop reason `max_tokens`.
  private static let maxTokensMessage = StatusBar.Message(
    title: String(localized: "The response is incomplete", bundle: .module),
    explanation: String(localized: "The model used its maximum number of output tokens.", bundle: .module),
    symbolName: AgentSymbol.maxTokens,
    identifier: "state-banner-max-tokens")

  /// The text for an idle state with the stop reason `max_turn_requests`.
  private static let maxTurnRequestsMessage = StatusBar.Message(
    title: String(localized: "The response reached its request limit", bundle: .module),
    explanation: "",
    symbolName: AgentSymbol.maxTurnRequests,
    identifier: "state-banner-max-turn-requests")

  /// The text for an idle state with the stop reason `refusal`.
  private static let refusalMessage = StatusBar.Message(
    title: String(localized: "The model refused to continue", bundle: .module),
    explanation: "",
    symbolName: AgentSymbol.refusal,
    identifier: "state-banner-refusal")

  /// The accessibility identifier of the text for an idle state with the
  /// stop reason `error`.
  public static let failedTurnIdentifier = "state-banner-error"

  /// The text for an idle state with the stop reason `error` (ACP schema
  /// alpha.8).
  ///
  /// - Parameter error: The error object of the idle state, or `nil` when the
  ///   agent gave none.
  /// - Returns: The text, a failure. When the agent gave an error object, the
  ///   explanation shows its `message`.
  private static func failedTurnMessage(error: ACPError?) -> StatusBar.Message {
    StatusBar.Message(
      title: String(localized: "The response failed", bundle: .module),
      explanation: error.map {
        String(localized: "The agent reported this failure: \($0.message)", bundle: .module)
      }
        ?? "",
      symbolName: EditorSymbol.severity(.error).systemImage,
      identifier: failedTurnIdentifier, severity: .failure)
  }
}

/// The ``StateBanner/Form/line`` form of a state bar: one line of the height
/// of the accessory row of the composer.
///
/// The line shows one capsule item of the row, on the capsule glass of the
/// status bar items: the symbol of the message in the tone of its severity
/// (with the live effect while the work goes on) and the title on one line,
/// truncated at its end. The round Show Error button follows it. The line
/// stands in the free width of the row, and the capsule hugs the title. The explanation is the help tag of the
/// line. The line is one accessibility container with the label of the
/// title; its text has the identifier of the message, and it reads the
/// title and the explanation.
private struct StateLine: View {
  /// The message of the line.
  let message: StatusBar.Message

  /// The closure of the Show Error button, or `nil` for no button.
  let showError: (@MainActor () -> Void)?

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme

  var body: some View {
    HStack(spacing: editorStyle.spacing.s) {
      // The symbol and the title are one item of the row: a capsule of the
      // capsule glass of the status bar items, at the row height, that hugs
      // the title. A title longer than the free width truncates at its end.
      // The glass keeps the text readable over the list that scrolls under
      // the composer, as the glass of the gauge does.
      HStack(spacing: editorStyle.spacing.s) {
        EditorSymbolImage(systemName: message.symbolName, tone: message.severity.tone, isLive: message.isOngoing)
          .help(message.symbolHelp ?? "")
        Text(message.title)
          .font(editorTheme.font(for: .ui, style: StatusLineContent.textStyle))
          .lineLimit(1)
          .truncationMode(.tail)
      }
      .padding(.horizontal, editorStyle.spacing.m)
      .composerRowItem()
      .capsuleGlass()
      .help(StatusTitleText.label(title: message.title, explanation: message.explanation))
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(StatusTitleText.label(title: message.title, explanation: message.explanation))
      .accessibilityIdentifier(message.identifier)
      if let showError {
        EditorButton(
          String(localized: "Show Error", bundle: .module), systemImage: StateBanner.showErrorSymbol, look: .action,
          action: showError
        )
        .circleAction(identifier: StateBanner.showErrorIdentifier)
      }
    }
    .onChrome()
    .composerRowItem()
    .accessibilityElement(children: .contain)
    .accessibilityLabel(message.title)
  }
}

extension TranscriptEntry {
  /// Whether the entry is an `ErrorEntry`.
  fileprivate var isError: Bool {
    guard case .error = self else { return false }
    return true
  }
}

#Preview("Agent runs") {
  StateBanner(session: .preview(transcript: [.update(.stateUpdate(.running(RunningStateUpdate())))]))
}

#Preview("Token limit") {
  StateBanner(session: .preview(transcript: [.update(.stateUpdate(.idle(IdleStateUpdate(stopReason: .maxTokens))))]))
}
