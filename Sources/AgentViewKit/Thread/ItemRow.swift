import EditorStyle
import FoundationModelsACPClient
import SwiftUI

/// The row of one transcript entry (plan.md §3.2, §3.6,
/// §8).
///
/// A row of a `TranscriptEntry` switches over the entry case. For each case,
/// it shows the override of the environment when there is one (see
/// ``SwiftUI/EnvironmentValues/toolCallViewOverride`` and the other keys of
/// the cases), and otherwise the default view of the case. The override gets
/// the entry object, so it reads the model directly. A user message, an agent
/// message, a thought, a tool call, a terminal, a plan, an unknown update, a
/// compaction, an error and a session message show by default in ``UserMessageView``,
/// ``AssistantMessageView``, ``ReasoningView``, ``ToolCallView``,
/// ``TerminalView``, ``TaskListView``, ``UnknownItemView``,
/// ``CompactionEntryView``, ``ErrorView`` and ``SessionMessageView``. The row itself reads nothing of
/// the entry: the item view reads the content, so a streamed chunk evaluates
/// the item view and not the row.
///
/// Each default view is in the item scope of its entry
/// (``AgentScopeKind``), so a host selects each row from the focused path.
/// A message and a tool call set their scope in their own views; the row
/// puts each other default view in its scope.
///
/// The row applies the decoration of the environment around itself (see
/// ``SwiftUI/View/transcriptItemDecoration(_:)``), with the entry and the
/// segment of the item scope of the entry. The decoration is not an
/// override: it wraps the override or the default view.
///
/// The row is the one place where the time decorator attaches to each row of
/// a ``ConversationView`` and an ``AgentThreadView``. When
/// ``SwiftUI/EnvironmentValues/showsTranscriptTiming`` is `true` (see
/// ``SwiftUI/View/transcriptTiming(_:)``), the row shows an
/// ``EntryTimingView`` of the entry below the item view. The default is no
/// time.
///
/// Two rows are equal when they show the same entry object. Apply
/// `.equatable()` to the row, so that a change to the transcript does not
/// evaluate the rows that did not change.
public struct ItemRow: View, Equatable {
  /// The start of the accessibility identifier of each row.
  public static let identifierPrefix = "item-row-"

  /// The start of the accessibility identifier of each placeholder view.
  public static let placeholderIdentifierPrefix = "item-placeholder-"

  /// The start of the ``BodyEvaluationCounter`` key of each row.
  public static let counterKeyPrefix = "row-"

  /// The start of the ``BodyEvaluationCounter`` key of the view that reads
  /// the content of a transcript entry.
  public static let contentCounterKeyPrefix = "row-content-"

  /// The transcript entry to show.
  private let entry: TranscriptEntry

  /// Makes the row of a transcript entry.
  ///
  /// - Parameter entry: The entry to show.
  public init(entry: TranscriptEntry) {
    self.entry = entry
  }

  /// The text identity of the row: the row key of the entry.
  var id: String {
    entry.rowKey
  }

  /// The accessibility identifier of the row of `id`.
  ///
  /// - Parameter id: The identifier of the item.
  /// - Returns: `item-row-<id>`.
  public static func identifier(for id: String) -> String {
    AccessibilityIdentifier.make(prefix: identifierPrefix, value: id)
  }

  /// The accessibility identifier of the placeholder view of `id`.
  ///
  /// Each item kind now has a default view, so no row shows a placeholder.
  /// Tests use this identifier to check that no placeholder comes back.
  ///
  /// - Parameter id: The identifier of the item.
  /// - Returns: `item-placeholder-<id>`.
  public static func placeholderIdentifier(for id: String) -> String {
    AccessibilityIdentifier.make(prefix: placeholderIdentifierPrefix, value: id)
  }

  /// The ``BodyEvaluationCounter`` key of the row of `id`.
  ///
  /// - Parameter id: The identifier of the item, or the start of it.
  /// - Returns: `row-<id>`.
  public static func counterKey(for id: String) -> String {
    BodyEvaluationKey.make(prefix: counterKeyPrefix, id: id)
  }

  /// The ``BodyEvaluationCounter`` key of the view that reads the content of
  /// the transcript entry of the row of `id`.
  ///
  /// The row of an entry does not read the entry, so a chunk does not
  /// evaluate the row. The item view of the entry notes this key each time
  /// that it reads the content again.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `row-content-<id>`.
  public static func contentCounterKey(for id: String) -> String {
    BodyEvaluationKey.make(prefix: contentCounterKeyPrefix, id: id)
  }

  /// Tells whether two rows show the same transcript entry object.
  ///
  /// An entry object keeps its identity for its whole life, so two rows of
  /// the same entry object are equal.
  ///
  /// - Parameters:
  ///   - lhs: A row.
  ///   - rhs: A row.
  /// - Returns: `true` when the two rows show the same entry object.
  public static func == (lhs: ItemRow, rhs: ItemRow) -> Bool {
    lhs.entry.id == rhs.entry.id
      && ObjectIdentifier(lhs.entry.object) == ObjectIdentifier(rhs.entry.object)
  }

  public var body: some View {
    let id = id
    #if DEBUG
      BodyEvaluationCounter.note(Self.counterKey(for: id))
    #endif
    return
      content
      .modifier(TranscriptTimingSlot(entry: entry))
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier(Self.identifier(for: id))
      .modifier(TranscriptItemDecorationSlot(entry: entry, form: .real))
  }

  /// The view of the entry: the override of its case, or the default view.
  ///
  /// The override and the default view get the entry object, so they read
  /// the values of the model directly. Neither one gets a copy of the entry.
  @ViewBuilder private var content: some View {
    switch entry {
    case .userMessage(let message):
      OverridableItemView(\.userMessageViewOverride, entry: message) { UserMessageView(entry: $0) }
    case .agentMessage(let message):
      OverridableItemView(\.assistantMessageViewOverride, entry: message) { AssistantMessageView(entry: $0) }
    case .thought(let thought):
      OverridableItemView(\.reasoningViewOverride, entry: thought) { scoped(ReasoningView(entry: $0), subject: $0) }
    case .toolCall(let toolCall):
      OverridableItemView(\.toolCallViewOverride, entry: toolCall) { ToolCallView(entry: $0) }
    case .terminal(let terminal):
      OverridableItemView(\.terminalViewOverride, entry: terminal) { scoped(TerminalView(entry: $0), subject: $0) }
    case .plan(let plan):
      OverridableItemView(\.planViewOverride, entry: plan) { scoped(TaskListView(entry: $0), subject: $0) }
    case .unknown(let unknown):
      OverridableItemView(\.unknownItemViewOverride, entry: unknown) { scoped(UnknownItemView(entry: $0), subject: $0) }
    case .error(let error):
      OverridableItemView(\.errorViewOverride, entry: error) { scoped(ErrorView(entry: $0), subject: $0) }
    case .compaction(let compaction):
      OverridableItemView(\.compactionEntryViewOverride, entry: compaction) { scoped(CompactionEntryView(entry: $0), subject: $0) }
    case .sessionMessage(let message):
      OverridableItemView(\.sessionMessageViewOverride, entry: message) { scoped(SessionMessageView(entry: $0), subject: $0) }
    }
  }

  /// The default view of a row kind with no item scope of its own, in the
  /// item scope of the entry (``FoundationModelsACPClient/TranscriptEntry/itemScopeSegment``).
  ///
  /// A message and a tool call set their scope in their own views. The other
  /// views also show outside a thread, such as a terminal in a permission
  /// request card, so the row and not the view adds their scope. An override
  /// of a case replaces the default view and its scope, as an override of a
  /// message or a tool call does.
  ///
  /// - Parameters:
  ///   - view: The default view of the entry.
  ///   - subject: The entry object, which a command reads with
  ///     `@FromTarget(kind:)` of the kind of the scope.
  /// - Returns: The view in the item scope of the entry.
  private func scoped(_ view: some View, subject: some Sendable) -> some View {
    view.agentItemScope(entry.itemScopeSegment, subject: subject)
  }
}

/// Shows the override of one transcript entry case, or the default view of
/// the case.
///
/// The view reads only the environment key of its case. Thus a change to the
/// override of a different case does not make this view invalid. The view
/// reads no value of the entry: the override or the default view reads it.
private struct OverridableItemView<Entry, Fallback: View>: View {
  /// The override of the case, or `nil`.
  @Environment private var override: ItemViewRenderer<Entry>?

  /// The entry object to show.
  let entry: Entry

  /// The function that makes the default view.
  let fallback: (Entry) -> Fallback

  /// Makes the view.
  ///
  /// - Parameters:
  ///   - key: The environment key of the override of the case.
  ///   - entry: The entry object to show.
  ///   - fallback: The function that makes the default view.
  init(
    _ key: KeyPath<EnvironmentValues, ItemViewRenderer<Entry>?>,
    entry: Entry,
    @ViewBuilder fallback: @escaping (Entry) -> Fallback
  ) {
    _override = Environment(key)
    self.entry = entry
    self.fallback = fallback
  }

  var body: some View {
    if let override {
      override(entry)
    } else {
      fallback(entry)
    }
  }
}

#Preview("Item rows") {
  EditorScrollView {
    VStack(alignment: .leading) {
      ForEach(SessionModel.previewSample.transcript) { entry in
        ItemRow(entry: entry)
      }
    }
  }
}
