import EditorCommands
import EditorCommandsUI
import SwiftUI

/// The scope of a thread where the keys of a verb bind (decision of the user,
/// 2026-12-07).
///
/// A navigation key moves the focus in the list that has the focus: the
/// arrows in the CUA keymap, the letters in Vim and the motion keys in
/// Emacs, from `StandardChords` of EditorKit. The transcript, the request
/// deck and the session path each use the same keys, so each list is a scope
/// of its own in the thread scope, and no chain of scopes binds one key to
/// two verbs. The commands stay at the thread scope: the menus, the palette
/// and a dispatch by id find them there. Only the keys bind at the scope of
/// the list (``AgentKeymap``).
///
/// Each list scope is a command scope that is no jump target and no nav stop
/// (`.targetable(.childrenOnly)`), so the rows, the cards and the crumbs in
/// it stay the targets of the jump and of the `nav.*` commands.
public nonisolated enum AgentKeyScope: CaseIterable, Sendable {
  /// The thread scope itself: a key works at each place in the thread.
  case thread

  /// The transcript: the list of the rows of the thread in
  /// ``ConversationView``.
  case transcript

  /// The request deck (``RequestDeck``).
  case requestDeck

  /// The session path: the crumbs of the sessions from the root to the shown
  /// session.
  case sessionPath

  /// The segment of the scope in the thread scope, or `nil` for the thread
  /// scope itself.
  public var segment: FocusSegment? {
    switch self {
    case .thread: nil
    case .transcript: FocusSegment(kind: AgentScopeKind.transcript)
    case .requestDeck: FocusSegment(kind: AgentScopeKind.requestDeck)
    case .sessionPath: FocusSegment(kind: AgentScopeKind.sessionPath)
    }
  }

  /// The path of the scope in the thread scope at `thread`.
  ///
  /// - Parameter thread: The path of the thread scope.
  /// - Returns: `thread` for ``thread``, and the path of the list scope in it
  ///   for each other scope.
  public func path(inThreadAt thread: FocusPath) -> FocusPath {
    segment.map(thread.appending) ?? thread
  }

  /// The name that VoiceOver speaks for the scope, or `nil` for the thread
  /// scope, which names itself.
  var accessibilityLabel: String? {
    switch self {
    case .thread: nil
    case .transcript: String(localized: "Transcript", bundle: .module)
    case .requestDeck: String(localized: "Requests", bundle: .module)
    case .sessionPath: String(localized: "Session Path", bundle: .module)
    }
  }
}

/// The scope of a list of the thread (``AgentKeyScope``) around a view.
///
/// The modifier adds the scope only when the nearest enclosing command scope
/// is an agent command scope: the keys of the list bind at the path of the
/// list in the thread (``AgentKeyScope/path(inThreadAt:)``). Elsewhere the
/// view does not change, so a list that a host shows alone does not become a
/// root scope, which would own the undo stack of its window, and a list in
/// another scope of the host gets no path that no key binds.
private struct AgentKeyScopeModifier: ViewModifier {
  /// The list scope.
  let scope: AgentKeyScope

  /// The segment of the nearest agent command scope, or `nil` out of one.
  @Environment(\.agentCommandScopeSegment) private var threadSegment

  /// The path of the nearest enclosing command scope, or `nil`.
  @Environment(\.commandScopePath) private var enclosingPath

  /// Tells if the nearest enclosing command scope is the agent command
  /// scope.
  private var isInThreadScope: Bool {
    threadSegment != nil && enclosingPath?.segments.last == threadSegment
  }

  func body(content: Content) -> some View {
    if isInThreadScope, let segment = scope.segment, let label = scope.accessibilityLabel {
      content
        .commandScope(segment: segment)
        .targetable(.childrenOnly)
        .commandScopeAccessibilityLabel(label)
    } else {
      content
    }
  }
}

extension View {
  /// Puts this view in the scope of a list of the thread: a command scope
  /// that is no jump target and no nav stop, with the name of the list for
  /// VoiceOver. Out of an agent command scope, and for
  /// ``AgentKeyScope/thread``, the view does not change.
  ///
  /// - Parameter scope: The list scope.
  /// - Returns: The view in the scope of the list.
  func agentKeyScope(_ scope: AgentKeyScope) -> some View {
    modifier(AgentKeyScopeModifier(scope: scope))
  }
}
