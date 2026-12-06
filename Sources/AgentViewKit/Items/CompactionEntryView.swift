import EditorStyle
import EditorSwiftUI
import EditorTheme
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The row of a context compaction of a `SessionModel` (plan.md §3.2; the
/// owner decision of 2026-10-04 in `Docs/decisions/acp-client-kit.md`).
///
/// A compaction changes only the model context of the agent. The transcript
/// keeps the full history, so the row is a mark at the position where the
/// compaction first appeared. The row shows that the agent compacted the
/// context, and the status from the last `compaction_update`, as its
/// EditorKit status token (`EditorStatus`):
///
/// | Status | Text |
/// |--------|------|
/// | `in_progress` | In progress |
/// | `completed` | Completed |
/// | `failed` | Failed, with the reason when the agent gave one |
/// | `cancelled` | Cancelled |
/// | no update yet | No status yet |
/// | other | Unknown, with the wire value |
///
/// Below the status, the row shows the ACP content blocks of the summary that
/// the compaction keeps, as the entry holds them, through an
/// ``EntryContentView``.
///
/// The view reads the entry object, so each later `compaction_update` and
/// each `compaction_summary_chunk` changes this row in place. Compaction is
/// stable ACP since schema alpha.8.
///
/// The row is content of the transcript, so it has no fill and no glass. A
/// separator stroke marks its edge
/// (`.inlineEdge(radius:)`, D113).
public struct CompactionEntryView: View, PrefixedAccessibilityIdentifier {
  /// The start of the accessibility identifier of the title and the status of
  /// each row. The rest is the row key of the entry.
  public static let identifierPrefix = "compaction-"

  /// The accessibility identifier of the reason of a failed compaction.
  public static let errorIdentifier = "compaction-error"

  /// The end of the accessibility identifier of the status symbol.
  private static let statusSuffix = "-status"

  /// The accessibility identifier of the status symbol of a compaction.
  ///
  /// - Parameter id: The row key of the entry.
  /// - Returns: `compaction-<id>-status`.
  public static func statusIdentifier(for id: String) -> String {
    identifier(for: id) + statusSuffix
  }

  /// The SF Symbol name of the row.
  static let symbolName = AgentSymbol.compaction

  /// The text after the row key in the start of the id of each summary
  /// block view.
  private static let summaryIDSuffix = "-summary"

  /// The compaction entry to show.
  let entry: CompactionEntry

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme

  /// Makes the row of a compaction entry of a `SessionModel`.
  ///
  /// - Parameter entry: The compaction entry to show.
  public init(entry: CompactionEntry) {
    self.entry = entry
  }

  /// The title of each row.
  private static var title: String {
    String(localized: "Context compaction", bundle: .module)
  }

  public var body: some View {
    let key = entry.id.rowKey
    ContentTileStack {
      header(key: key)
    } body: {
      if let error = entry.error {
        EditorLabel(AttributedString(error, attributes: AttributeContainer().foregroundColor(editorTheme.severityError)))
          .font(editorTheme.font(for: .ui, style: .callout))
          .accessibilityIdentifier(Self.errorIdentifier)
      }
      summary(key: key)
        .environment(\.rowCardTail, true)
    }
    .rowCard()
  }

  /// The symbol, the title and the status of the row.
  ///
  /// The status is the EditorKit status token of the compaction
  /// (`EditorStatus`): the symbol of the compaction draws in its tone, live
  /// while the compaction runs, and its label, with the wire value of a
  /// status that the kit does not know, is the explanation.
  ///
  /// - Parameter key: The row key of the entry.
  /// - Returns: The header.
  private func header(key: String) -> some View {
    let status = EditorStatus(entry.status)
    // The title is the element of the header. A container element here
    // merges into the element of an `ItemRow` and loses its identifier. The
    // title reads the status, which the status column shows as a symbol.
    return RowHeader {
      EditorSymbolImage(systemName: Self.symbolName, tone: .neutral)
    } title: {
      RowTitle(Self.title)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(StatusTitleText.label(title: Self.title, explanation: status.summary))
        .accessibilityIdentifier(Self.identifier(for: key))
    } status: {
      StatusSymbol(status: status, identifier: Self.statusIdentifier(for: key))
    }
  }

  /// The ACP blocks of the summary that the compaction keeps, as the entry
  /// holds them.
  ///
  /// - Parameter key: The row key of the entry. The id of each block view is
  ///   `<key>-summary-<index>`.
  /// - Returns: An ``EntryContentView`` of the summary.
  private func summary(key: String) -> some View {
    EntryContentView(content: entry.summary, id: key + Self.summaryIDSuffix)
  }
}

#Preview("Compaction") {
  let update = CompactionUpdate(
    compactionId: CompactionId(rawValue: "preview-compaction"),
    status: .completed,
    summary: .value([.text(TextContent(text: "The user asked why the build fails. The agent added an import."))]))
  if let entry = PreviewFixtures.entry(.update(.compactionUpdate(update)), as: CompactionEntry.self) {
    CompactionEntryView(entry: entry)
  }
}
