import EditorCommands
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The store of the expanded blocks of each session that a
/// ``ConversationView`` showed, when the host gives no store.
///
/// The height cache of the rows needs a store
/// (``TranscriptStaticRowHeights/makeCache(theme:expandedBlocks:hasDefaultLook:messageFooter:imageFolder:toolCallOutputHidden:pictureByteLimit:)``),
/// so a view with no store from the host has no cache. The view thus
/// makes one store for each session. A store keys its decisions by the row
/// key of an entry, so a new session of the view does not read the
/// decisions of the session before it, and a return to a session gets its
/// decisions again, as ``SessionAnchorStore`` keeps the scroll position of
/// each session.
@MainActor
final class SessionExpandedBlocks {
  /// The store of each session id.
  private var stores: [SessionId: ExpandedBlocksStore] = [:]

  /// The store of a session, made at the first request.
  ///
  /// The view reads the store in its body. The dictionary is not observed,
  /// so a new store invalidates no view.
  ///
  /// - Parameter id: The id of the session.
  /// - Returns: The store.
  func store(for id: SessionId) -> ExpandedBlocksStore {
    if let existing = stores[id] { return existing }
    let made = ExpandedBlocksStore()
    stores[id] = made
    return made
  }
}

/// Gives the store of the expanded blocks of a ``ConversationView`` to the
/// agent command target of an enclosing agent command scope of the same
/// session (``SwiftUI/View/agentCommandScope(session:)``).
///
/// The scope reads the store of the environment at its own place, which is
/// above the view. When the host gives no store, the view makes its own
/// store, and the scope sees none. Thus Expand All of the scope acts on the
/// store of the rows and of the height cache only with this modifier. The
/// modifier adds the store to the target as a nested scope of the same
/// session adds its parts (``AgentCommandMount`` with no scope of its own).
///
/// The view gives only its own store. A store of the host is the store of
/// the scope too, and the teardown of the mount would remove it from the
/// target.
struct ConversationExpandedBlocksHandoff: ViewModifier {
  /// The session of the view.
  let session: SessionModel

  /// The store that the view made itself, or `nil` when the host gives the
  /// store.
  let ownStore: ExpandedBlocksStore?

  /// The target of the enclosing agent command scope, or `nil`.
  @Environment(\.agentCommandTarget) private var enclosingTarget

  /// The segment of the enclosing agent command scope, or `nil`.
  @Environment(\.agentCommandScopeSegment) private var enclosingSegment

  // `Self.Content` names the content of the modifier, and not the content
  // type of FoundationModelsACP.
  func body(content: Self.Content) -> some View {
    // The mount is in the background, so a change of the condition does
    // not change the identity of the content.
    content.background {
      if let ownStore, let enclosingTarget, enclosingSegment == AgentCommandTarget.segment(for: session) {
        AgentCommandMount(target: enclosingTarget, scope: nil, anchors: nil, expandedBlocks: ownStore)
      }
    }
  }
}
