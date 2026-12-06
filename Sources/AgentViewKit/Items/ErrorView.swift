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
/// The view is a card with a symbol, a title, and a detail with the JSON-RPC
/// code and the message of the entry. When the entry has `data`, the card
/// also shows the data as JSON. The view reads the entry object at the time
/// of the body. The model keeps the errors: the kit keeps no error list.
///
/// The card is a row of the transcript, or of the activity timeline. Both are
/// content, so the card has no fill and no glass. A separator stroke marks
/// its edge (`.inlineEdge(radius:)`, D113).
public struct ErrorView: View {
  /// The accessibility identifier of the text of each card.
  public static let identifier = "error-acp"

  /// The accessibility identifier of the JSON data of an error entry.
  public static let dataIdentifier = "error-data"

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
    /// The short title of the card.
    public let title: String

    /// The text below the title.
    public let detail: String

    /// The SF Symbol name of the card.
    public let symbolName: String
  }

  /// The error entry to show.
  let entry: ErrorEntry

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.themeSecondary) private var themeSecondary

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
  /// - Returns: The title, the detail with the code and the message, and the
  ///   symbol.
  public static func content(code: Int, message: String) -> Content {
    Content(
      title: String(localized: "The agent sent an error", bundle: .module),
      detail: String(localized: "Error \(String(code)): \(message)", bundle: .module),
      symbolName: EditorSymbol.severity(.error).systemImage)
  }

  /// The title line of the error with its symbol in the error tone, and the data of the error below it.
  public var body: some View {
    let content = Self.content(code: entry.code.wireValue, message: entry.message)
    ContentTileStack {
      // The title is the element of the card. A container element here
      // merges into the element of an `ItemRow` and loses its identifier.
      // A status never stands at the leading edge (the user, 2026-12-06):
      // the neutral symbol in the symbol column shows what the row is, and
      // the error symbol stands in the status column.
      RowHeader {
        EditorSymbolImage(systemName: AgentSymbol.errorRow, tone: .neutral)
      } title: {
        RowTitle(content.title)
          .accessibilityElement(children: .ignore)
          .accessibilityLabel(StatusTitleText.label(title: content.title, explanation: content.detail))
          .accessibilityIdentifier(Self.identifier)
      } status: {
        StatusSymbol(status: Self.status(symbolName: content.symbolName), identifier: Self.statusIdentifier)
      }
    } body: {
      // The title reads the detail, so the detail is hidden from VoiceOver.
      EditorLabel(verbatim: content.detail)
        .editorTextColor(.secondary)
        .font(editorTheme.font(for: .ui, style: .callout))
        .accessibilityHidden(true)
      if let data = entry.data?.prettyPrinted {
        // A read-only EditorKit view, so that the data is part of the one
        // selection of the thread (Docs/decisions/text-selection.md).
        PreviewField(.code(data, language: LanguageID("json")))
          .accessibilityIdentifier(Self.dataIdentifier)
      }
    }
    .rowCard()
  }
}

#Preview("Error") {
  if let entry = PreviewFixtures.entry(
    .error(code: .internalError, message: "The agent stopped before it sent an answer."), as: ErrorEntry.self)
  {
    ErrorView(entry: entry)
  }
}
