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
/// ``SwiftUI/View/transcriptItemDecoration(_:)``, or set a full decoration
/// and a light decoration for the moving rows with
/// ``SwiftUI/View/transcriptItemDecoration(_:moving:)``.
public typealias TranscriptItemDecoration = @MainActor (TranscriptEntry, FocusSegment, AnyView) -> AnyView

/// The two decorations of the rows of the transcript entries (card
/// ^gf3m4df): the full decoration, and the decoration of the still
/// pictures of the moving rows.
struct TranscriptItemDecorations {
  /// The decoration of a real row and of a flat row that waits at rest.
  let full: TranscriptItemDecoration

  /// The decoration of a flat row while the rows move.
  let moving: TranscriptItemDecoration

  /// The decoration of a row in a slot form.
  ///
  /// - Parameter form: The slot form of the row. A real row gives
  ///   ``TranscriptSlotForm/real``.
  /// - Returns: ``moving`` for ``TranscriptSlotForm/still``, and ``full``
  ///   for each other form.
  func decoration(for form: TranscriptSlotForm) -> TranscriptItemDecoration {
    switch form {
    case .still: moving
    case .real, .waiting: full
    }
  }

  /// Gives the ``TranscriptItemDecoration`` of a decoration function.
  ///
  /// - Parameter decorate: The function that makes the decorated row.
  /// - Returns: The function, with the decorated row in an `AnyView`.
  static func erase<Decorated: View>(
    _ decorate: @escaping @MainActor (TranscriptEntry, FocusSegment, AnyView) -> Decorated
  ) -> TranscriptItemDecoration {
    { entry, itemScope, row in AnyView(decorate(entry, itemScope, row)) }
  }
}

extension TranscriptItemDecorations {
  /// Gives the two decorations of one decoration function: the function
  /// decorates the rows in all forms.
  ///
  /// - Parameter decoration: The decoration of all forms.
  init(all decoration: @escaping TranscriptItemDecoration) {
    self.init(full: decoration, moving: decoration)
  }
}

extension EnvironmentValues {
  /// The two decorations of the rows, or `nil` for no decoration. Only
  /// ``TranscriptItemDecorationSlot`` reads it.
  @Entry var transcriptItemDecorations: TranscriptItemDecorations? = nil

  /// The decoration of the row of each transcript entry, or `nil` for no
  /// decoration. See ``SwiftUI/View/transcriptItemDecoration(_:)``.
  ///
  /// The value is the full decoration. A set of the value sets the same
  /// decoration for the moving rows too, and thus replaces a decoration of
  /// ``SwiftUI/View/transcriptItemDecoration(_:moving:)``.
  ///
  /// The decoration is not an item view override
  /// (``SwiftUI/EnvironmentValues/toolCallViewOverride`` and the other keys
  /// of the cases): the rows keep their default look.
  public var transcriptItemDecoration: TranscriptItemDecoration? {
    get { transcriptItemDecorations?.full }
    set { transcriptItemDecorations = newValue.map(TranscriptItemDecorations.init(all:)) }
  }
}

extension View {
  /// Puts a view around the row of each transcript entry in this view, such
  /// as a selection ring, item commands, a context menu or a click action.
  ///
  /// The kit applies the decoration to the row of each entry kind: to the
  /// default view of the entry or its item view override, and to the still
  /// picture of a row while the rows of a thread move
  /// (``TranscriptStaticRow``). Thus a selection ring stays on a row during
  /// a scroll. To give the still pictures of the moving rows a lighter
  /// decoration, use ``SwiftUI/View/transcriptItemDecoration(_:moving:)``.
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
  /// modifier, also an outer
  /// ``SwiftUI/View/transcriptItemDecoration(_:moving:)``.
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
    environment(\.transcriptItemDecoration, TranscriptItemDecorations.erase(decorate))
  }

  /// Puts a view around the row of each transcript entry in this view, and
  /// a lighter view around the still picture of each row while the rows
  /// move (card ^gf3m4df).
  ///
  /// The kit applies `decorate` to the row of each entry kind: to the
  /// default view of the entry or its item view override, and to the still
  /// picture of a row that waits at rest (a press on it makes the row
  /// real). Thus a row at rest keeps all its commands.
  ///
  /// The kit applies `moving` only to the still picture of a row while the
  /// rows of a thread move (``TranscriptStaticRow``). Many rows come and go
  /// during a scroll, so a light `moving` decoration makes the scroll
  /// faster. A moving picture takes no click while it moves, so `moving`
  /// needs no command, click action or context menu. Keep only what must
  /// show during a scroll, such as a selection ring. A press stops the
  /// scroll, and the row comes to rest with the full decoration.
  ///
  /// The two decorations obey the rules of
  /// ``SwiftUI/View/transcriptItemDecoration(_:)``: **a decoration must not
  /// change the size of the row**.
  ///
  /// This view has one decoration. An inner modifier replaces an outer
  /// modifier.
  ///
  /// - Parameters:
  ///   - decorate: The full decoration: the function that gets the entry of
  ///     the row, the segment of the item scope of the row
  ///     (``AgentScopeKind``) and the row view, and makes the decorated
  ///     row. It decorates the real rows and the still pictures of the rows
  ///     at rest.
  ///   - moving: The decoration of the still pictures of the rows while the
  ///     rows move. It gets the same values as `decorate`.
  /// - Returns: A view that gives the two decorations to its subtree.
  public func transcriptItemDecoration<Decorated: View, Moving: View>(
    @ViewBuilder _ decorate: @escaping @MainActor (
      _ entry: TranscriptEntry, _ itemScope: FocusSegment, _ row: AnyView
    ) -> Decorated,
    @ViewBuilder moving: @escaping @MainActor (
      _ entry: TranscriptEntry, _ itemScope: FocusSegment, _ row: AnyView
    ) -> Moving
  ) -> some View {
    environment(
      \.transcriptItemDecorations,
      TranscriptItemDecorations(
        full: TranscriptItemDecorations.erase(decorate), moving: TranscriptItemDecorations.erase(moving)))
  }
}

/// Applies the decoration of the environment
/// (``SwiftUI/EnvironmentValues/transcriptItemDecorations``) to the row of
/// one transcript entry.
///
/// ``ItemRow`` applies it to the row of each entry, and
/// ``TranscriptStaticRow`` applies it to the flat form of a static row,
/// which shows in place of the item row. Thus each form of a row has the
/// decoration one time. The slot form of the row picks the decoration
/// (``TranscriptItemDecorations/decoration(for:)``): the flat form of a
/// moving row gets the moving decoration. Only this modifier reads the
/// decoration, so a new decoration does not evaluate the body of the row.
struct TranscriptItemDecorationSlot: ViewModifier {
  /// The entry of the row.
  let entry: TranscriptEntry

  /// The slot form of the decorated view. An ``ItemRow`` gives
  /// ``TranscriptSlotForm/real``, also inside a static row that keeps the
  /// views of its real row, so it gets the full decoration.
  let form: TranscriptSlotForm

  /// The decorations of the environment, or `nil`.
  @Environment(\.transcriptItemDecorations) private var decorations

  func body(content: Content) -> some View {
    if let decoration = decorations?.decoration(for: form) {
      decoration(entry, entry.itemScopeSegment, AnyView(content))
    } else {
      content
    }
  }
}
