import EditorSwiftUI
import EditorTheme
import FoundationModelsACPClient
import SwiftUI

/// A status of the kit in a row: EditorKit's `EditorStatusLabel` in the
/// caption font of the theme, with an accessibility identifier.
///
/// The status of an MCP server in ``ConnectionRow`` shows this view. The
/// label stays one accessibility element: its label is the label of the
/// status, and its value and its help tag are the detail. A status in a row
/// of a thread is a ``StatusSymbol`` with no text (the user, 2026-12-05).
struct StatusCaption: View {
  /// The status to show.
  let status: EditorStatus

  /// The accessibility identifier of the label.
  let identifier: String

  @Environment(\.editorTheme) private var editorTheme

  var body: some View {
    EditorStatusLabel(status)
      .font(editorTheme.font(for: .ui, style: .caption))
      .accessibilityIdentifier(identifier)
  }
}

/// A status of the kit as its symbol only, with no text, as the status
/// symbol of a tool call row (``ToolStatusImage``): EditorKit's
/// `EditorSymbolImage` in the tone of the status, with the live symbol
/// effect of a status that goes on.
///
/// The send state of a user message (``SendStateSymbol``) and the status of
/// the MCP server of a ``ToolCallView`` that waits for the server show this
/// view at the trailing edge of a header line (the user, 2026-12-05). The
/// symbol is one accessibility element with the image trait. Its label is
/// the label of the status, and its help tag is the detail of the status,
/// or the label when the status has no detail.
struct StatusSymbol: View {
  /// The status to show.
  let status: EditorStatus

  /// The accessibility identifier of the symbol, or an empty string for
  /// none.
  let identifier: String

  var body: some View {
    EditorSymbolImage(systemName: status.systemImage, tone: status.tone)
      .liveSymbolEffect(isActive: status.isLive)
      .accessibilityElement()
      .accessibilityAddTraits(.isImage)
      .accessibilityLabel(status.label)
      .accessibilityIdentifier(identifier)
      .help(status.detail ?? status.label)
  }
}

#Preview("A pending, a sent and a failed message") {
  VStack(alignment: .leading) {
    ForEach([SendState.pending, .sent, .failed], id: \.self) { state in
      StatusCaption(status: EditorStatus(state), identifier: "preview-send-state")
    }
  }
  .padding()
}
