import SwiftUI

/// The groups of the agent commands that a host can turn off (D105 (f)).
///
/// Each ``AgentCommandVerb``, each ``AgentAttachmentVerb`` and each value
/// command (``ConfigValueCommand``) is in exactly one group. A scope does not
/// register a verb of a group that is off. Thus the verb does not show in the
/// menus, the context menus or the command palette, and its keys resolve to
/// nothing. A host gives the groups to turn off with
/// ``SwiftUI/View/agentCommandGroups(off:)``.
///
/// | Group | Verbs |
/// | --- | --- |
/// | ``compose`` | Send Message, Move Focus to Composer |
/// | ``control`` | Stop, Approve Request, Approve Always, Approve and Switch to Auto Mode, Reject Request, Reject Always |
/// | ``navigate`` | Next Prompt, Previous Prompt, Next Request, Previous Request, Scroll to Top, Scroll to Bottom, Expand All, Show Details, Go to Parent Session, Open Child Session, Next Sibling Session, Previous Sibling Session, Jump to Session |
/// | ``clipboard`` | Copy Message, Copy Thread, Copy Code Block, Copy Tool Call, Copy Request, Copy Session Title |
/// | ``export`` | Export as Markdown… |
/// | ``fork`` | Fork from Here |
/// | ``find`` | Find Next, Find Previous, Clear Search Hits |
/// | ``statusBar`` | Show Context Use |
/// | ``attachment`` | Open, Reveal in Finder, Quick Look, Share…, Save…, Inspect, Copy (``AgentAttachmentVerb``) |
/// | ``sideCard`` | Send to Chat, Open, Close (``SideCardVerb``) |
/// | ``config`` | One command for each value of each select config option (``ConfigValueCommand``) |
///
/// A scope of a read-only session (TestudoApp D208 (i)) does not register
/// the verbs of the groups that change the session (``changesSession``):
/// ``compose``, ``control``, ``fork`` and ``config``. With the composer of the host
/// (``SwiftUI/View/threadComposer(placeholder:onSubmit:)``), it registers the
/// verbs of ``compose``, which give the prompt to the host.
/// While a thread view shows the unavailable message of the host, the verbs
/// that need the transcript (``AgentCommandVerb/needsTranscript``) are not
/// available: the verbs of ``clipboard``, ``export`` and ``find``, and the
/// verbs of ``navigate`` that act on the list.
///
/// KanbanViewKit and SnapshotViewKit use the same shape. A group with the same
/// job in two kits has the same last word in its ``id``, for example
/// `navigate` and `clipboard`.
public nonisolated enum AgentCommandGroup: String, CaseIterable, Sendable {
  /// The verbs that write and send a prompt.
  case compose

  /// The verbs that stop the agent and answer its requests.
  case control

  /// The verbs that move in the thread and in the requests, and that expand
  /// its items.
  case navigate

  /// The verbs that copy the text of the thread to the pasteboard.
  case clipboard

  /// The verbs that save the thread to a file. These verbs do not use the
  /// pasteboard. Thus a host that turns off ``clipboard`` keeps them.
  case export

  /// The verbs that start a new session from the thread (D205). The host
  /// runs the fork, and the verb is in the registry only when the host gives
  /// its action (``SwiftUI/View/onForkFromHere(unavailableReason:_:)``).
  case fork

  /// The verbs that go through the search hits of the thread and remove
  /// them (TestudoApp D207 (f)). With the group off, Esc does not remove the
  /// hits.
  case find

  /// The verbs of the status bar of the composer, such as the popover of
  /// its context gauge (Testudo D228). These verbs only read the session.
  case statusBar

  /// The verbs that act on an attached file (AVK-11). The scope of each
  /// attachment registers them, and not the scope of the thread.
  case attachment

  /// The verbs of a side card of `/btw` (D205). The scope of each
  /// ``SideQuestionCard`` registers them, and not the scope of the thread.
  case sideCard

  /// The commands that set a select config option of the session to one of
  /// its values (TestudoApp D218). The scope of the thread registers one
  /// command for each value (``ConfigValueCommand``), and they are no verbs.
  case config

  /// The id of the group, `agent.<group>`. It has the prefix of the command
  /// ids of the kit.
  public var id: String {
    AgentCommandVerb.idPrefix + rawValue
  }

  /// The thread verbs of the group, in the order of the verbs. The groups
  /// ``attachment``, ``sideCard`` and ``config`` have no thread verb; see
  /// ``attachmentVerbs``, ``sideCardVerbs`` and ``ConfigValueCommand``.
  public var verbs: [AgentCommandVerb] {
    AgentCommandVerb.allCases.filter { $0.group == self }
  }

  /// The attachment verbs of the group, in the order of the verbs. Only the
  /// group ``attachment`` has attachment verbs.
  public var attachmentVerbs: [AgentAttachmentVerb] {
    AgentAttachmentVerb.allCases.filter { $0.group == self }
  }

  /// The side card verbs of the group, in the order of the verbs. Only the
  /// group ``sideCard`` has side card verbs.
  public var sideCardVerbs: [SideCardVerb] {
    SideCardVerb.allCases.filter { $0.group == self }
  }

  /// Tells if the thread verbs of the group change the session, or act on
  /// the composer that changes it.
  ///
  /// The groups ``compose``, ``control``, ``fork`` and ``config`` change the
  /// session. A thread scope of a read-only session (`SessionModel.isReadOnly`,
  /// the shared session of TestudoApp D208 (i)) does not register their
  /// commands (``AgentCommandTarget/registers(_:)`` and
  /// ``AgentCommandTarget/registersConfigValues``). Thus no menu, context menu,
  /// palette row or key of the thread gives them. The other groups only
  /// read the thread, so the read-only scope keeps them. When the host gives
  /// its composer to the read-only thread
  /// (``SwiftUI/View/threadComposer(placeholder:onSubmit:)``), the scope
  /// registers the verbs of ``compose``: the composer gives each prompt to
  /// the closure of the host, not to the session.
  public var changesSession: Bool {
    switch self {
    case .compose, .control, .fork, .config: true
    case .navigate, .clipboard, .export, .find, .statusBar, .attachment, .sideCard: false
    }
  }
}

nonisolated extension AgentCommandVerb {
  /// Tells if the verb needs the transcript: it reads the text of the
  /// session, or it acts on the list of the transcript.
  ///
  /// The verbs of the groups ``AgentCommandGroup/clipboard``,
  /// ``AgentCommandGroup/export`` and ``AgentCommandGroup/find`` read the
  /// text of the session, but Copy Request and Copy Session Title, which read
  /// a request card and the session path. Next Prompt, Previous Prompt,
  /// Scroll to Top, Scroll to Bottom, Expand All and Show Details of
  /// ``AgentCommandGroup/navigate`` act on the list. While a thread view shows the unavailable message of the host
  /// (``SwiftUI/View/threadUnavailable(_:)``), no list shows, and these verbs
  /// are not available (``AgentCommandTarget/isSessionUnavailable``).
  ///
  /// The other verbs of ``AgentCommandGroup/navigate`` stay: Next Request
  /// and Previous Request act on the request deck, and Go to Parent Session,
  /// Open Child Session, Next Sibling Session, Previous Sibling Session and
  /// Jump to Session act on the session tree.
  public var needsTranscript: Bool {
    switch self {
    case .copyMessage, .copyThread, .copyCodeBlock, .exportMarkdown, .findNextHit, .findPreviousHit,
      .clearSearchHits, .jumpToNext, .jumpToPrevious, .scrollToTop, .scrollToBottom,
      .toggleExpandAll, .copyToolCall, .toggleErrorDetails:
      true
    case .send, .sendNow, .focusComposer, .insertMention, .leaveComposer, .cancel, .approvePending, .approveAlways,
      .approveAndSwitchToAuto, .rejectPending, .rejectAlways,
      .nextRequest, .previousRequest, .goToParent, .openChild, .nextSibling, .previousSibling,
      .jumpToSession, .forkFromHere, .showContextUse, .copyRequest, .copySessionTitle:
      false
    }
  }

  /// The group of the verb.
  public var group: AgentCommandGroup {
    switch self {
    case .send, .sendNow, .focusComposer, .insertMention, .leaveComposer: .compose
    case .cancel, .approvePending, .approveAlways, .approveAndSwitchToAuto, .rejectPending, .rejectAlways: .control
    case .jumpToNext, .jumpToPrevious, .nextRequest, .previousRequest, .scrollToTop, .scrollToBottom,
      .toggleExpandAll, .toggleErrorDetails, .goToParent, .openChild, .nextSibling, .previousSibling,
      .jumpToSession:
      .navigate
    case .copyMessage, .copyThread, .copyCodeBlock, .copyToolCall, .copyRequest, .copySessionTitle: .clipboard
    case .exportMarkdown: .export
    case .forkFromHere: .fork
    case .findNextHit, .findPreviousHit, .clearSearchHits: .find
    case .showContextUse: .statusBar
    }
  }
}

extension EnvironmentValues {
  /// The groups of the agent commands that the scopes in this view do not
  /// register. The value is empty until a view sets it with
  /// ``SwiftUI/View/agentCommandGroups(off:)``.
  @Entry var agentCommandGroupsOff: Set<AgentCommandGroup> = []
}

extension View {
  /// Turns off groups of the agent commands for each agent command scope in
  /// this view (D105 (f)).
  ///
  /// The scope of ``SwiftUI/View/agentCommandScope(session:)``, the scope
  /// that an ``AgentThreadView`` applies and the scope of each attachment do
  /// not register the verbs of the groups. With ``AgentCommandGroup/attachment``
  /// off, the attachment views also show no action buttons. Apply the
  /// modifier outside the scope. A change of the groups takes effect at the
  /// next update of the scope.
  ///
  /// ```swift
  /// AgentThreadView(session: session)
  ///   .agentCommandGroups(off: [.clipboard])
  /// ```
  ///
  /// - Parameter groups: The groups to turn off.
  /// - Returns: A view that gives `groups` to the scopes in it.
  public func agentCommandGroups(off groups: Set<AgentCommandGroup>) -> some View {
    environment(\.agentCommandGroupsOff, groups)
  }
}
