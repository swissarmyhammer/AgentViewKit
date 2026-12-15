import EditorStyle
import EditorSwiftUI
import EditorTheme
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// A vertical list of the work of the agent in the transcript of a
/// `SessionModel` (plan.md §9 C).
///
/// The timeline shows one row for each `ThoughtEntry`, `ToolCallEntry`,
/// `TerminalEntry` and `ErrorEntry` of `SessionModel.transcript`, in
/// transcript order. The other entries show no row. The model does not put
/// the entries in groups by prompt, so the timeline shows no section for
/// each prompt and no time bar. The title of a
/// thought row tells the `duration` of the thought entry from the client
/// model, as ``ReasoningView/completedTitle(duration:)`` gives it. The kit
/// records no time. A new entry of the model adds a row with no other step.
///
/// The body reads only the transcript. Each row reads its own entry object,
/// so a status change of a tool call evaluates only the row of that call.
///
/// A click on a row expands the matching view below it: ``ReasoningView``,
/// ``ToolCallView``, ``TerminalView`` or ``ErrorView``. The open state of a
/// row is view state, keyed by the row key of the entry.
///
/// A tool call row shows the symbol of its kind, its title, and the symbol of
/// its status (``ToolStatusSymbol``). The label of the row is the title and
/// the status, as in ``ToolCallView/accessibilityLabel(title:status:)``.
///
/// The row button of an entry has the identifier from
/// ``rowIdentifier(for:)``, and its expanded view has the identifier from
/// ``detailIdentifier(for:)``. Both take the
/// ``FoundationModelsACPClient/TranscriptEntry/ID/rowKey`` of the entry.
///
/// The rows have no margin around them (^rgsq3k4): the layout that holds the
/// timeline gives one, such as `.scrollContentMargins(\.rowPadding)`.
public struct ActivityTimeline: View {
  /// The accessibility identifier of the timeline.
  public static let identifier = "activity-timeline"

  /// The accessibility identifier of the empty state.
  public static let emptyStateIdentifier = "activity-timeline-empty"

  /// The start of the accessibility identifier of each row button.
  public static let rowIdentifierPrefix = "activity-entry-"

  /// The end of the accessibility identifier of an expanded view.
  static let detailSuffix = "-detail"

  /// The accessibility hint of the header of a closed row.
  static var showsDetailsHint: String { String(localized: "Shows the details", bundle: .module) }

  /// The accessibility hint of the header of an open row.
  static var hidesDetailsHint: String { String(localized: "Hides the details", bundle: .module) }

  /// The SF Symbol name of the empty state.
  static let emptySymbolName = AgentSymbol.activity

  /// The session model whose transcript the timeline shows.
  let session: SessionModel

  /// The row keys of the expanded rows.
  @State private var expandedRows: Set<String> = []

  @Environment(\.editorStyle) private var editorStyle

  /// Makes the timeline of the transcript of a session model.
  ///
  /// - Parameter session: The session model whose transcript the timeline
  ///   shows.
  public init(session: SessionModel) {
    self.session = session
  }

  // MARK: - Identifiers

  /// The accessibility identifier of the row button of an entry.
  ///
  /// - Parameter key: The row key of the entry.
  /// - Returns: `activity-entry-<key>`.
  public static func rowIdentifier(for key: String) -> String {
    AccessibilityIdentifier.make(prefix: rowIdentifierPrefix, value: key)
  }

  /// The accessibility identifier of the expanded view of an entry.
  ///
  /// - Parameter key: The row key of the entry.
  /// - Returns: `activity-entry-<key>-detail`.
  public static func detailIdentifier(for key: String) -> String {
    rowIdentifier(for: key) + detailSuffix
  }

  // MARK: - Body

  /// A row for each entry of the activity, or the empty state when the activity has no entries.
  public var body: some View {
    let entries = session.transcript.compactMap(TimelineEntry.init(entry:))
    VStack(spacing: 0) {
      if entries.isEmpty {
        ThemedEmptyState(
          title: Text("No Activity", bundle: .module),
          systemImage: Self.emptySymbolName,
          description: Text("Tool calls and reasoning show here.", bundle: .module)
        )
        .accessibilityIdentifier(Self.emptyStateIdentifier)
      } else {
        EditorScrollView {
          VStack(alignment: .leading, spacing: editorStyle.spacing.xs) {
            ForEach(entries) { entry in
              let key = entry.id.rowKey
              ActivityEntryRow(
                entry: entry,
                isExpanded: expandedRows.contains(key),
                onToggle: { toggle(key) }
              )
            }
          }
        }
      }
    }
    .environment(\.sessionModel, session)
    .contentContainer(identifier: Self.identifier)
  }

  /// Expands or collapses the row of `key`.
  ///
  /// - Parameter key: The row key of the entry.
  private func toggle(_ key: String) {
    if expandedRows.contains(key) {
      expandedRows.remove(key)
    } else {
      expandedRows.insert(key)
    }
  }
}

/// A transcript entry that has a row in an ``ActivityTimeline``.
///
/// Each case holds the observable object of the model, and no copy of its
/// data.
private enum TimelineEntry: Identifiable {
  /// A thought of the agent.
  case thought(ThoughtEntry)

  /// A tool call.
  case toolCall(ToolCallEntry)

  /// An agent-owned terminal.
  case terminal(TerminalEntry)

  /// An error that the client shows in the transcript.
  case error(ErrorEntry)

  /// Makes the timeline entry of a transcript entry.
  ///
  /// - Parameter entry: The transcript entry.
  /// - Returns: `nil` for a user message, an agent message, a plan, an
  ///   unknown update, a compaction and a session message, which have no row.
  init?(entry: TranscriptEntry) {
    switch entry {
    case .thought(let thought): self = .thought(thought)
    case .toolCall(let toolCall): self = .toolCall(toolCall)
    case .terminal(let terminal): self = .terminal(terminal)
    case .error(let error): self = .error(error)
    case .userMessage, .agentMessage, .plan, .unknown, .compaction, .sessionMessage: return nil
    }
  }

  /// The stable identity of the transcript entry.
  var id: TranscriptEntry.ID {
    switch self {
    case .thought(let entry): entry.id
    case .toolCall(let entry): entry.id
    case .terminal(let entry): entry.id
    case .error(let entry): entry.id
    }
  }
}

/// One row of an ``ActivityTimeline``, and its expanded view.
private struct ActivityEntryRow: View {
  /// The symbol, the text and the tone of a row.
  fileprivate struct Appearance {
    /// The text of the row.
    let title: String

    /// The SF Symbol name of the row.
    let symbolName: String

    /// The tone of the theme the symbol draws in.
    let tone: EditorSymbol.Tone

    /// The status of a tool call row, or `nil` for a row with no status.
    var status: FoundationModelsACP.ToolCallStatus? = nil

    /// The label that VoiceOver reads for the row: the title, and the status
    /// of a tool call.
    var label: String {
      status.map { ToolCallView.accessibilityLabel(title: title, status: $0) } ?? title
    }
  }

  /// The symbol of a thought row.
  static let thoughtSymbol = EditorSymbol.tool(.think)

  /// The entry to show.
  let entry: TimelineEntry

  /// `true` while the matching view shows.
  let isExpanded: Bool

  /// The function that expands or collapses the row.
  let onToggle: @MainActor () -> Void

  @Environment(\.editorStyle) private var editorStyle

  var body: some View {
    let key = entry.id.rowKey
    let appearance = appearance
    VStack(alignment: .leading, spacing: editorStyle.spacing.xs) {
      // The header is EditorKit's `EditorPlainButton`: the theme, and the
      // one focus ring of EditorKit.
      EditorPlainButton(appearance.label, action: onToggle) {
        // The header line of each row of a conversation (`RowHeader`): the
        // chevron in the action column, and the status in the last column.
        RowHeader {
          EditorSymbolImage(systemName: appearance.symbolName, tone: appearance.tone)
        } title: {
          RowTitle(appearance.title)
        } action: {
          RowChevron(isExpanded: isExpanded)
        } status: {
          if let status = appearance.status {
            StatusGlyph(EditorStatus(status))
          }
        }
        .contentShape(Rectangle())
      }
      .accessibilityHint(isExpanded ? ActivityTimeline.hidesDetailsHint : ActivityTimeline.showsDetailsHint)
      .accessibilityIdentifier(ActivityTimeline.rowIdentifier(for: key))
      if isExpanded {
        detail
          .contentContainer(identifier: ActivityTimeline.detailIdentifier(for: key))
      }
    }
  }

  // MARK: - Content

  /// The symbol, the text and the tone of the row, from the entry object.
  private var appearance: Appearance {
    switch entry {
    case .thought(let thought):
      Appearance(
        title: ReasoningView.completedTitle(duration: thought.duration), symbol: Self.thoughtSymbol)
    case .toolCall(let toolCall):
      toolCallAppearance(toolCall)
    case .terminal(let terminal):
      Appearance(
        title: terminal.command ?? String(localized: "Terminal", bundle: .module),
        symbol: .tool(.execute))
    case .error(let error):
      errorAppearance(ErrorView.content(code: error.code.wireValue, message: error.message))
    }
  }

  /// The appearance of a tool call row.
  ///
  /// - Parameter toolCall: The tool call entry.
  /// - Returns: The title, the symbol of the kind, and the status. The row
  ///   shows the status with its own symbol, so the status does not show
  ///   with color only.
  private func toolCallAppearance(_ toolCall: ToolCallEntry) -> Appearance {
    Appearance(
      title: ToolCallView.displayTitle(toolCall.shownTitle),
      symbol: .tool(.init(toolCall.shownKind)),
      status: toolCall.shownStatus)
  }

  /// The appearance of an error row.
  ///
  /// - Parameter content: The content of the error card.
  /// - Returns: The title and the symbol of the card, with the error color of
  ///   the EditorKit theme.
  private func errorAppearance(_ content: ErrorView.Content) -> Appearance {
    Appearance(title: content.title, symbolName: content.symbolName, tone: .error)
  }

  /// The view that a click on the row shows.
  @ViewBuilder private var detail: some View {
    switch entry {
    case .thought(let thought):
      ReasoningView(entry: thought)
    case .toolCall(let toolCall):
      ToolCallView(entry: toolCall)
    case .terminal(let terminal):
      TerminalView(entry: terminal)
    case .error(let error):
      ErrorView(entry: error)
    }
  }
}

extension ActivityEntryRow.Appearance {
  /// Makes the appearance of a row that shows an EditorKit symbol, in the
  /// tone of the symbol.
  ///
  /// - Parameters:
  ///   - title: The text of the row.
  ///   - symbol: The symbol of the row.
  ///   - status: The status of a tool call row, or `nil` for a row with no
  ///     status.
  init(title: String, symbol: EditorSymbol, status: FoundationModelsACP.ToolCallStatus? = nil) {
    self.init(title: title, symbolName: symbol.systemImage, tone: symbol.tone, status: status)
  }
}

#Preview("Activity timeline") {
  ActivityTimeline(session: .previewSample)
    .scrollContentMargins(\.rowPadding)
}
