import EditorCommands
import FoundationModelsACPClient
import SwiftUI

/// A function that puts a view around the row of one transcript entry
/// (card ^j4dwm2g).
///
/// The function gets three values:
///
/// - The transcript entry of the row.
/// - The segment of the item scope of the row (``AgentScopeKind``), such as
///   `agentMessage:<rowKey>` or `agentThought:<rowKey>`. The item scope of
///   the row is inside the row view, so a command, a click or a context
///   menu of the decoration acts at the path of that scope.
/// - The row view.
///
/// The function gives the decorated row. Set it with
/// ``SwiftUI/View/transcriptItemDecoration(_:)``.
public typealias TranscriptItemDecoration = @MainActor (TranscriptEntry, FocusSegment, AnyView) -> AnyView

extension EnvironmentValues {
  /// The decoration of the row of each transcript entry, or `nil` for no
  /// decoration. See ``SwiftUI/View/transcriptItemDecoration(_:)``.
  ///
  /// The decoration is not an item view override
  /// (``SwiftUI/EnvironmentValues/toolCallViewOverride`` and the other keys
  /// of the cases): the rows keep their default look.
  @Entry public var transcriptItemDecoration: TranscriptItemDecoration? = nil
}

extension View {
  /// Puts a view around the row of each transcript entry in this view, such
  /// as a selection ring, item commands, a context menu or a click action.
  ///
  /// The kit applies the decoration to the row of each entry kind: to the
  /// default view of the entry or its item view override, and to the still
  /// picture of a row while the rows of a thread move
  /// (``TranscriptStaticRow``). Thus a selection ring stays on a row during
  /// a scroll.
  ///
  /// A decoration is not an item view override. The rows keep their default
  /// look, so the thread keeps its row height cache and the still pictures
  /// of the moving rows. The height cache computes the height of each row
  /// from the default view of the row, so **a decoration must not change
  /// the size of the row**. Use an overlay, a background, a gesture, a
  /// command, a context menu or an accessibility trait. Do not add a
  /// padding, a frame, a border inset or a view in a stack beside the row.
  /// To change the size or the content of a row, use an item view override,
  /// such as ``SwiftUI/View/toolCallView(_:)``.
  ///
  /// This view has one decoration. An inner modifier replaces an outer
  /// modifier.
  ///
  /// - Parameter decorate: The function that gets the entry of the row, the
  ///   segment of the item scope of the row (``AgentScopeKind``) and the
  ///   row view, and makes the decorated row.
  /// - Returns: A view that gives the decoration to its subtree.
  public func transcriptItemDecoration<Decorated: View>(
    @ViewBuilder _ decorate: @escaping @MainActor (
      _ entry: TranscriptEntry, _ itemScope: FocusSegment, _ row: AnyView
    ) -> Decorated
  ) -> some View {
    environment(\.transcriptItemDecoration) { entry, itemScope, row in
      AnyView(decorate(entry, itemScope, row))
    }
  }
}

/// Applies the decoration of the environment
/// (``SwiftUI/EnvironmentValues/transcriptItemDecoration``) to the row of
/// one transcript entry.
///
/// ``ItemRow`` applies it to the row of each entry, and
/// ``TranscriptStaticRow`` applies it to the flat form of a moving row,
/// which shows in place of the item row. Thus each form of a row has the
/// decoration one time. Only this modifier reads the decoration, so a new
/// decoration does not evaluate the body of the row.
struct TranscriptItemDecorationSlot: ViewModifier {
  /// The entry of the row.
  let entry: TranscriptEntry

  /// The decoration of the environment, or `nil`.
  @Environment(\.transcriptItemDecoration) private var decoration

  func body(content: Content) -> some View {
    if let decoration {
      decoration(entry, entry.itemScopeSegment, AnyView(content))
    } else {
      content
    }
  }
}
