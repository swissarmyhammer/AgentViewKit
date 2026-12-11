import EditorCommands
import EditorCommandsUI
import EditorStyle
import EditorSwiftUI
import EditorText
import EditorTheme
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The default view of an `ErrorEntry` of a `SessionModel` (plan.md §3.8
/// "Error rows", §9 A2).
///
/// The card shows the plain message of the agent first, as the title of its
/// header line (HIG Alerts: avoid a title like "Error 329347 occurred"; card
/// ^twkd2yt). The whole message, the JSON-RPC code and the data of the
/// entry, as JSON, are behind the disclosure of the card, closed by default.
/// A press on the disclosure button of the header line runs Show Details
/// (``AgentCommandVerb/toggleErrorDetails``),
/// the command that the context menu of the row, the View menu and the
/// palette run, so each one opens and closes the same disclosure. With no
/// command scope, the press opens and closes the disclosure itself. The
/// header line has one line, so the open details show the whole message as
/// content. The title shows no tooltip (the user, 2026-12-10: "no help text
/// in the UI"); its accessibility label is the whole message.
///
/// The open state is in the ``ExpandedBlocksStore`` of the environment,
/// keyed by the entry, so Expand All opens the card too. With no store in
/// the environment, the view keeps a store of its own. The view reads the
/// entry object at the time of the body. The model keeps the errors: the kit
/// keeps no error list.
///
/// The card is a row of the transcript, or of the activity timeline. Both are
/// content, so the card has no fill and no glass. A separator stroke marks
/// its edge (`.inlineEdge(radius:)`, D113).
public struct ErrorView: View {
  /// The accessibility identifier of the text of each card.
  public static let identifier = "error-acp"

  /// The accessibility identifier of the JSON data of an error entry.
  public static let dataIdentifier = "error-data"

  /// The accessibility identifier of the line of the code of an error entry.
  public static let codeIdentifier = "error-code"

  /// The accessibility identifier of the line of the whole message of an
  /// error entry, in the open details.
  public static let messageIdentifier = "error-message"

  /// The accessibility identifier of the button of the disclosure, which
  /// shows and hides the code and the data.
  public static let disclosureIdentifier = "error-details"

  /// The accessibility identifier of the error symbol in the status column
  /// of the header line.
  public static let statusIdentifier = "error-status"

  /// The status of the row: the error symbol in the error tone, with the
  /// label of a failed status.
  ///
  /// - Parameter symbolName: The SF Symbol name of the error.
  /// - Returns: The status.
  static func status(symbolName: String) -> EditorStatus {
    EditorStatus(systemName: symbolName, tone: .error, label: EditorStatus(EditorSymbol.Status.failed).label)
  }

  /// The text and the symbol of a card.
  public struct Content: Equatable, Sendable {
    /// The title of the card: the message of the agent.
    public let title: String

    /// The line of the code, behind the disclosure of the card.
    public let detail: String

    /// The whole message of the agent, behind the disclosure of the card,
    /// or `nil` when the message is empty.
    public let message: String?

    /// The SF Symbol name of the card.
    public let symbolName: String
  }

  /// The error entry to show.
  let entry: ErrorEntry

  /// The store that the view uses when the environment has no store.
  @State private var ownStore = ExpandedBlocksStore()

  @Environment(\.expandedBlocksStore) private var environmentStore
  @Environment(\.agentCommandSystem) private var commandSystem
  @Environment(\.commandScopePath) private var scopePath
  @Environment(\.editorTheme) private var editorTheme

  /// Makes the card of an error entry of a `SessionModel`.
  ///
  /// - Parameter entry: The error entry to show.
  public init(entry: ErrorEntry) {
    self.entry = entry
  }

  /// The content of the card of an ACP JSON-RPC error.
  ///
  /// - Parameters:
  ///   - code: The JSON-RPC error code.
  ///   - message: The error message.
  /// - Returns: The message as the title, or a plain title for an empty
  ///   message, the line of the code, the whole message, and the symbol.
  public static func content(code: Int, message: String) -> Content {
    let message = message.trimmingCharacters(in: .whitespacesAndNewlines)
    return Content(
      title: message.isEmpty ? String(localized: "The agent sent an error", bundle: .module) : message,
      detail: String(localized: "Error code: \(String(code))", bundle: .module),
      message: message.isEmpty ? nil : message,
      symbolName: EditorSymbol.severity(.error).systemImage)
  }

  /// The header line with the message, and the whole message, the code and
  /// the data below it while the disclosure is open.
  public var body: some View {
    let content = Self.content(code: entry.code.wireValue, message: entry.message)
    let isExpanded = store.isExpanded(entry: .error(entry))
    ContentTileStack {
      // A status never stands at the leading edge (the user, 2026-12-06):
      // the neutral symbol in the symbol column shows what the row is, and
      // the error symbol stands in the status column.
      RowHeader {
        EditorSymbolImage(systemName: AgentSymbol.errorRow, tone: .neutral)
      } title: {
        // The title is the element of the card. A container element here
        // merges into the element of an `ItemRow` and loses its identifier.
        RowTitle(content.title)
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(content.title)
          .accessibilityIdentifier(Self.identifier)
      } action: {
        EditorPlainButton(Self.disclosureTitle(isExpanded: isExpanded), action: toggle) {
          RowChevron(isExpanded: isExpanded)
        }
        .accessibilityIdentifier(Self.disclosureIdentifier)
      } status: {
        StatusSymbol(status: Self.status(symbolName: content.symbolName), identifier: Self.statusIdentifier)
      }
    } body: {
      if isExpanded {
        if let message = content.message {
          EditorLabel(verbatim: message)
            .font(editorTheme.font(for: .ui, style: .callout))
            .accessibilityIdentifier(Self.messageIdentifier)
        }
        EditorLabel(verbatim: content.detail)
          .editorTextColor(.secondary)
          .font(editorTheme.font(for: .ui, style: .callout))
          .accessibilityIdentifier(Self.codeIdentifier)
        if let data = entry.data?.prettyPrinted {
          // A read-only EditorKit view, so that the data is part of the one
          // selection of the thread (Docs/decisions/text-selection.md).
          PreviewField(.code(data, language: LanguageID("json")))
            .accessibilityIdentifier(Self.dataIdentifier)
        }
      }
    }
    .rowCard()
  }

  /// The title of the button of the disclosure: the title of the command
  /// that it runs in the state of the card.
  ///
  /// - Parameter isExpanded: Whether the code and the data show.
  /// - Returns: Show Details, or Hide Details while they show.
  static func disclosureTitle(isExpanded: Bool) -> String {
    AgentCommandVerb.toggleErrorDetails.title(isOn: isExpanded)
  }

  /// The store of the open state: the store of the environment, or the
  /// store of the view.
  private var store: ExpandedBlocksStore {
    environmentStore ?? ownStore
  }

  /// Opens or closes the disclosure: runs Show Details at the scope of the
  /// row, or toggles the store when no command scope runs it.
  private func toggle() {
    guard
      !AgentCommandDispatch.perform(AgentCommandVerb.toggleErrorDetails.id, in: commandSystem, at: scopePath)
    else { return }
    store.toggle(entry: .error(entry))
  }
}

#Preview("Error") {
  if let entry = PreviewFixtures.entry(
    .error(code: .internalError, message: "The agent stopped before it sent an answer."), as: ErrorEntry.self)
  {
    ErrorView(entry: entry)
  }
}
