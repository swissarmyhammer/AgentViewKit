import EditorCommands
import EditorStyle
import EditorSwiftUI
import FoundationModelsACPClient
import SwiftUI

/// The reasoning of the agent, as a collapsible block (plan.md §5, §9 B):
/// the view of a `ThoughtEntry` of a `SessionModel` (plan.md §3.2).
///
/// The block has the complete look: the title is "Thought for D", with the
/// `duration` of the thought entry from the client model, or "Thought" when
/// the entry has no duration (for example a thought that did not end yet, or
/// a replayed thought). The kit records no time. The session
/// model does not tell whether a thought is in progress, so the view shows
/// the ACP content blocks as the entry holds them, with no kit record between
/// the entry and the view (``ThoughtEntryBlock``). Only the views that read
/// `agentState` show that the agent works. The view reads the content of the
/// entry, so a streamed chunk evaluates only this view. A thought and an
/// agent message with the same `messageId` are two entries, so they show in
/// two rows.
///
/// The user decision is in the ``ExpandedBlocksStore`` of the environment,
/// keyed by the row key of the entry. A block with no user decision uses the
/// ``ExpandedBlocksStore/defaultExpanded`` policy of the store, which is
/// closed by default. When the environment has no store, the view uses a
/// store of its own.
public struct ReasoningView: View {
  /// The start of the accessibility identifier of each block.
  public static let identifierPrefix = "reasoning-"

  /// The end of the accessibility identifier of the title.
  static let titleSuffix = "-title"

  /// The end of the accessibility identifier of the expand button.
  static let toggleSuffix = "-toggle"

  /// The end of the accessibility identifier of the body.
  static let bodySuffix = "-body"

  /// The thought entry to show.
  let entry: ThoughtEntry

  /// Makes the reasoning block of a thought entry of a session transcript.
  ///
  /// The block has the complete look, also while the agent runs.
  ///
  /// - Parameter entry: The thought to show.
  public init(entry: ThoughtEntry) {
    self.entry = entry
  }

  /// The accessibility identifier of the block of `id`.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `reasoning-<id>`.
  public static func identifier(for id: String) -> String {
    AccessibilityIdentifier.make(prefix: identifierPrefix, value: id)
  }

  /// The accessibility identifier of the title of a complete block.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `reasoning-<id>-title`.
  public static func titleIdentifier(for id: String) -> String {
    identifier(for: id) + titleSuffix
  }

  /// The accessibility identifier of the expand button.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `reasoning-<id>-toggle`.
  public static func toggleIdentifier(for id: String) -> String {
    identifier(for: id) + toggleSuffix
  }

  /// The accessibility identifier of the body.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `reasoning-<id>-body`.
  public static func bodyIdentifier(for id: String) -> String {
    identifier(for: id) + bodySuffix
  }

  /// The title of a complete block.
  ///
  /// - Parameter duration: The `duration` of the thought entry, from the
  ///   client model, or `nil` when the thought has no end time or no start
  ///   time.
  /// - Returns: "Thought for D", with the duration in whole units of the
  ///   system duration formatter, such as "Thought for 3 seconds", or
  ///   "Thought" when ``EntryTimingView/spokenDuration(_:locale:)`` gives
  ///   no duration text.
  public static func completedTitle(duration: TimeInterval?) -> String {
    EntryTimingView.durationPhrase(duration) {
      String(localized: "Thought for \($0)", bundle: .module)
    } fallback: {
      String(localized: "Thought", bundle: .module)
    }
  }

  /// The label that VoiceOver reads for a block (plan.md §6).
  ///
  /// - Parameters:
  ///   - isInProgress: Whether the agent still reasons.
  ///   - duration: The `duration` of the thought entry, or `nil` when it is
  ///     not known.
  /// - Returns: "Reasoning, in progress" while in progress, "Reasoning, D"
  ///   with the duration in whole units of the system duration formatter
  ///   when complete, or "Reasoning" when complete with no shown duration.
  public static func accessibilityLabel(isInProgress: Bool, duration: TimeInterval?) -> String {
    if isInProgress {
      return String(localized: "Reasoning, in progress", bundle: .module)
    }
    return EntryTimingView.durationPhrase(duration) {
      String(localized: "Reasoning, \($0)", bundle: .module)
    } fallback: {
      String(localized: "Reasoning", bundle: .module)
    }
  }

  public var body: some View {
    ThoughtEntryBlock(entry: entry)
  }
}

/// The collapsible block of one reasoning. See ``ReasoningView``.
///
/// The block shows the complete title, an expand button, and its content
/// while it is open. ``ThoughtEntryBlock`` gives the ACP content of a thought
/// entry. The title and the label read the `duration` of `policyEntry`.
struct ReasoningBlock<Content: View>: View {
  /// The id of the reasoning: the row key of the entry. It keys the
  /// accessibility identifiers.
  let id: String

  /// The transcript entry that keys the user decision in the store, and that
  /// the ``ExpandedBlocksStore/defaultExpanded`` policy of the store reads.
  let policyEntry: TranscriptEntry

  /// Makes the content of the open block. The block calls it in its body
  /// only while it is open, so a closed block does not read the values of
  /// the content.
  @ViewBuilder let content: () -> Content

  /// The store that the view uses when the environment has no store.
  @State private var ownStore = ExpandedBlocksStore()

  @Environment(\.expandedBlocksStore) private var environmentStore
  @Environment(\.themeSecondary) private var themeSecondary

  var body: some View {
    let store = environmentStore ?? ownStore
    let expanded = isExpanded(in: store)
    let duration = policyEntry.timing.duration
    ContentTileStack {
      header(store: store, expanded: expanded, duration: duration)
    } body: {
      if expanded {
        content()
          .foregroundStyle(themeSecondary)
          .environment(\.rowCardTail, true)
          .contentContainer(identifier: ReasoningView.bodyIdentifier(for: id))
      }
    }
    .rowCard()
    .contentContainer(identifier: ReasoningView.identifier(for: id))
    .accessibilityLabel(ReasoningView.accessibilityLabel(isInProgress: false, duration: duration))
    // The row is a container with this block as its one child. The second
    // hidden child keeps SwiftUI from merging the block into the row, so
    // the block keeps its identifier. See `contentContainer(identifier:)`.
    .background { Color.clear.accessibilityHidden(true) }
  }

  /// Tells if the block is open.
  ///
  /// - Parameter store: The store of the user decisions.
  /// - Returns: The user decision, or the store policy for the entry when
  ///   there is no decision.
  private func isExpanded(in store: ExpandedBlocksStore) -> Bool {
    store.isExpanded(entry: policyEntry)
  }

  /// The title and the expand button (``ReasoningHeader``).
  ///
  /// - Parameters:
  ///   - store: The store of the user decisions.
  ///   - expanded: `true` while the block is open.
  ///   - duration: The `duration` of the thought entry, or `nil`.
  /// - Returns: The header view.
  private func header(store: ExpandedBlocksStore, expanded: Bool, duration: TimeInterval?) -> some View {
    ReasoningHeader(id: id, title: ReasoningView.completedTitle(duration: duration), isExpanded: expanded) {
      store.toggle(entry: policyEntry)
    }
  }
}

/// The header of a block of reasoning: a ``RowHeader`` with the symbol of a
/// thought, the title, and the chevron of the rows (``RowChevron``) as the
/// expand button in the action column. The accessibility value of the
/// button is "Expanded" or "Collapsed", as for a tool call.
///
/// ``ReasoningBlock`` shows it, and the flat form of a static row draws a
/// picture of it (``TranscriptChromeLine/thoughtHeader(title:)``, card
/// ^9ync5h3).
///
/// In the scope of its thought row (`agentThought:<rowKey>`), the expand
/// button is the button of Show Reasoning / Hide Reasoning
/// (`agent.toggleReasoning`), which the header adds at that scope, so a
/// press, Space, the context menu and the palette run the same command (card
/// ^y9b0k3f), and a plain click on the header runs that command too, as
/// Return does (EditorKit `.runsDefaultActionOnClick()`). Out of that scope,
/// such as in the picture of a static row, the button runs `toggle`.
struct ReasoningHeader: View {
  /// The SF Symbol of the expand button while the block is open: the
  /// chevron of the rows, turned down.
  static let expandedSymbol = "chevron.down"

  /// The id of the reasoning: the row key of the entry. It keys the
  /// accessibility identifiers and the scope of the thought row.
  let id: String

  /// The title: "Thought for D", or "Thought" with no shown duration
  /// (``ReasoningView/completedTitle(duration:)``).
  let title: String

  /// Whether the block is open.
  let isExpanded: Bool

  /// The action of the expand button out of the scope of the thought row: it
  /// opens or closes the block.
  let toggle: @MainActor () -> Void

  var body: some View {
    RowHeader {
      EditorSymbolImage(.tool(.think))
    } title: {
      RowTitle(title, look: .secondary)
        .accessibilityIdentifier(ReasoningView.titleIdentifier(for: id))
    } action: {
      OwnScopeCommandView(segment: Self.thoughtSegment(id: id)) {
        [.toggleReasoning(isExpanded: { isExpanded }, toggle)]
      } bound: {
        EditorToolbarButton(command: .toggleReasoning)
          .editorButtonCaptions(.hidden)
      } unbound: {
        EditorPlainButton(
          isExpanded
            ? String(localized: "Hide Reasoning", bundle: .module)
            : String(localized: "Show Reasoning", bundle: .module),
          action: toggle
        ) {
          RowChevron(isExpanded: isExpanded)
            .contentShape(Rectangle())
        }
      }
      .accessibilityValue(isExpanded ? Text("Expanded", bundle: .module) : Text("Collapsed", bundle: .module))
      .accessibilityIdentifier(ReasoningView.toggleIdentifier(for: id))
    }
    .contentShape(Rectangle())
    .clickRuns(.toggleReasoning, inScopeOf: Self.thoughtSegment(id: id))
  }

  /// The segment of the scope of the thought row of `id`.
  ///
  /// - Parameter id: The id of the reasoning.
  /// - Returns: The segment.
  private static func thoughtSegment(id: String) -> FocusSegment {
    FocusSegment(kind: AgentScopeKind.thought, id: id)
  }
}

#Preview("Thought") {
  if let entry = PreviewFixtures.firstEntry(in: .previewSample, as: ThoughtEntry.self) {
    ReasoningView(entry: entry)
  }
}
