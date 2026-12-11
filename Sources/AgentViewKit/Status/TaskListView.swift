import EditorStyle
import EditorSwiftUI
import EditorTheme
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The task list of the agent: the checklist of one plan (plan.md §3.8
/// "Plan view", §9 C).
///
/// The view shows one `PlanTranscriptEntry` of a `SessionModel` at its
/// position in the transcript: the header and the entries of the plan, with
/// no list. The client model keeps a plan with a `planId` at
/// the position where it first appeared, and a plan with no `planId` is a new
/// entry (plan.md §3.7 "Plans"). Content that the kit does not know shows
/// with its type, and its JSON shows when the user expands it.
///
/// Each entry shows a status symbol, the text of the task, and a priority
/// symbol with the priority tint. Each priority has a different symbol. An
/// entry in progress shows its status symbol with the variable color effect,
/// and no spinner. A cancelled entry shows
/// its text with a strikethrough.
///
/// The accessibility label of each entry is the text, the status, and the
/// priority, such as `Read the file, In progress, High priority`.
public struct TaskListView: View {
  /// The start of the accessibility identifier of each entry.
  public static let entryIdentifierPrefix = "task-entry-"

  /// The start of the accessibility identifier of each plan header.
  public static let planIdentifierPrefix = "task-plan-"

  /// The start of the accessibility identifier of the unknown content of a
  /// plan entry of a `SessionModel`.
  public static let unknownContentIdentifierPrefix = "task-plan-unknown-"

  /// The plan entry to show.
  let entry: PlanTranscriptEntry

  /// Makes the task list of one plan entry of a `SessionModel`, for the row
  /// of the entry in the transcript.
  ///
  /// - Parameter entry: The plan entry to show.
  public init(entry: PlanTranscriptEntry) {
    self.entry = entry
  }

  // MARK: - Identifiers

  /// The accessibility identifier of the entry at `index` in the plan of the
  /// row `key`.
  ///
  /// - Parameters:
  ///   - key: The row key of a plan entry of a `SessionModel`.
  ///   - index: The position of the entry in the plan, from `0`.
  /// - Returns: `task-entry-<key>-<index>`.
  public static func entryIdentifier(row key: String, index: Int) -> String {
    "\(entryIdentifierPrefix)\(key)-\(index)"
  }

  /// The accessibility identifier of the header of the plan of the row `key`.
  ///
  /// - Parameter key: The row key of a plan entry of a `SessionModel`.
  /// - Returns: `task-plan-<key>`.
  public static func planIdentifier(row key: String) -> String {
    AccessibilityIdentifier.make(prefix: planIdentifierPrefix, value: key)
  }

  /// The accessibility identifier of the unknown content of the plan entry of
  /// the row `key`.
  ///
  /// - Parameter key: The row key of a plan entry of a `SessionModel`.
  /// - Returns: `task-plan-unknown-<key>`.
  public static func unknownContentIdentifier(row key: String) -> String {
    AccessibilityIdentifier.make(prefix: unknownContentIdentifierPrefix, value: key)
  }

  // MARK: - Labels

  /// The SF Symbol name of a priority. Each priority has a different symbol,
  /// so that the priority does not show with color only.
  ///
  /// - Parameter priority: The ACP priority of an entry.
  /// - Returns: The symbol name. An unknown priority gives the symbol of an
  ///   unknown value.
  static func prioritySymbol(_ priority: FoundationModelsACP.PlanEntryPriority) -> String {
    switch priority {
    case .high: ItemPriority.high.systemImage
    case .medium: ItemPriority.medium.systemImage
    case .low: ItemPriority.low.systemImage
    case .unknown: ItemStatus.unknown.systemImage
    }
  }

  /// The name of a priority, for the accessibility label of an entry.
  ///
  /// - Parameter priority: The ACP priority of an entry.
  /// - Returns: The name of the priority. An unknown priority gives its wire
  ///   string.
  public static func priorityLabel(_ priority: FoundationModelsACP.PlanEntryPriority) -> String {
    switch priority {
    case .high: String(localized: "High priority", bundle: .module)
    case .medium: String(localized: "Medium priority", bundle: .module)
    case .low: String(localized: "Low priority", bundle: .module)
    case .unknown(let wireValue):
      String(localized: "Unknown priority: \(wireValue)", bundle: .module)
    }
  }

  /// The text of an ACP plan entry, as its row shows it. A cancelled entry
  /// has a line through its text.
  ///
  /// - Parameter entry: The entry, as the plan entry of a `SessionModel`
  ///   holds it.
  /// - Returns: The content of the entry, with a strikethrough when the
  ///   entry is cancelled.
  static func entryText(_ entry: FoundationModelsACP.PlanEntry) -> AttributedString {
    var text = AttributedString(entry.content)
    if entry.status == .cancelled {
      text.inlinePresentationIntent = .strikethrough
    }
    return text
  }

  /// The find marks of a search hit on the text of an ACP plan entry
  /// (TestudoApp D207 (f)): the label marks of the matches of the terms of
  /// the hit in the content of the entry
  /// (``TranscriptSearchMatches/labelMarks(of:in:)``).
  ///
  /// - Parameters:
  ///   - entry: The entry, as the plan entry of a `SessionModel` holds it.
  ///   - mark: The search mark of the row of the plan, or `nil` when the
  ///     plan has no hit.
  /// - Returns: The marks, or an empty list when the plan has no hit or the
  ///   hit has no terms.
  static func entryMarks(
    _ entry: FoundationModelsACP.PlanEntry, mark: TranscriptSearchMark?
  ) -> [EditorLabelMark] {
    TranscriptSearchMatches.labelMarks(of: mark, in: entry.content)
  }

  /// The accessibility label of an ACP plan entry.
  ///
  /// - Parameter entry: The entry, as the plan entry of a `SessionModel`
  ///   holds it.
  /// - Returns: The text, the status, and the priority in one localized
  ///   string, such as "Change the parser, In progress, Medium priority".
  public static func entryLabel(_ entry: FoundationModelsACP.PlanEntry) -> String {
    let status = EditorStatus(entry.status).summary
    let priority = priorityLabel(entry.priority)
    return String(
      localized: "task-list.entry-label", defaultValue: "\(entry.content), \(status), \(priority)", bundle: .module,
      comment: "The VoiceOver label of a step of a plan: its text, its status, then its priority.")
  }

  /// The header text of the ACP entries of a plan.
  ///
  /// - Parameter entries: The entries of the plan, as the plan entry of a
  ///   `SessionModel` holds them.
  /// - Returns: The number of completed entries of the total, such as
  ///   `2 of 5 done`.
  public static func headerText(for entries: [FoundationModelsACP.PlanEntry]) -> String {
    let done = entries.count { $0.status == .completed }
    return String(localized: "\(done) of \(entries.count) done", bundle: .module)
  }

  // MARK: - Body

  /// The view reads the entry object, so a new plan update for the same
  /// `planId` changes this view in place.
  public var body: some View {
    let key = entry.id.rowKey
    ContentTileStack {
      if let unknown = entry.unknownContent {
        JSONDisclosure(
          id: key,
          title: String(localized: "Unknown plan content: \(unknown.type)", bundle: .module),
          json: unknown.payload.prettyPrinted,
          identifier: TaskListView.unknownContentIdentifier(row: key),
          isExpanded: false)
      } else {
        RowHeader {
          EditorSymbolImage(systemName: AgentSymbol.plan, tone: .neutral)
        } title: {
          RowTitle(TaskListView.headerText(for: entry.entries))
            .accessibilityIdentifier(TaskListView.planIdentifier(row: key))
        }
      }
    } body: {
      if entry.unknownContent == nil {
        ForEach(Array(entry.entries.enumerated()), id: \.offset) { index, item in
          PlanEntryRow(entry: item)
            .accessibilityIdentifier(TaskListView.entryIdentifier(row: key, index: index))
        }
      }
    }
    .rowCard()
  }
}

/// One step of a plan: a ``RowHeader`` with the symbol of the priority, the
/// text, and the status symbol in the status column, the last one, where
/// each row of a conversation shows its status (the user, 2026-12-06).
///
/// The text can wrap. The text of a cancelled step has a strikethrough and
/// the secondary color.
private struct PlanEntryRow: View {
  /// The step.
  let entry: FoundationModelsACP.PlanEntry

  @Environment(\.transcriptSearchMark) private var searchMark
  @Environment(\.editorTheme) private var editorTheme

  var body: some View {
    RowHeader {
      EditorSymbolImage(systemName: TaskListView.prioritySymbol(entry.priority), tone: .init(entry.priority))
    } title: {
      // The body font of the UI role: the height cache measures the label
      // in this font (`TranscriptRowRule.planRow(_:)`).
      EditorLabel(TaskListView.entryText(entry))
        .editorTextColor(entry.status == .cancelled ? .secondary : .primary)
        .editorMarks(TaskListView.entryMarks(entry, mark: searchMark))
        .font(editorTheme.font(for: .ui, style: .body))
    } status: {
      StatusGlyph(EditorStatus(entry.status))
    }
    // The element has the frame of the header line, from the symbol column
    // to the status column. With no shape, its frame is the union of its
    // parts, and a symbol wider than its column makes it wider.
    .contentShape(.accessibility, Rectangle())
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(TaskListView.entryLabel(entry))
    .accessibilityAddTraits(.isStaticText)
  }
}

#Preview("Plan") {
  if let entry = PreviewFixtures.entry(.plan(PreviewFixtures.releasePlan), as: PlanTranscriptEntry.self) {
    TaskListView(entry: entry)
  }
}
