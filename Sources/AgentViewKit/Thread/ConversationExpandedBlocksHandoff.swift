import EditorCommands
import FoundationModelsACPClient
import SwiftUI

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

  func body(content: Content) -> some View {
    // The mount is in the background, so a change of the condition does
    // not change the identity of the content.
    content.background {
      if let ownStore, let enclosingTarget, enclosingSegment == AgentCommandTarget.segment(for: session) {
        AgentCommandMount(target: enclosingTarget, scope: nil, anchors: nil, expandedBlocks: ownStore)
      }
    }
  }
}
