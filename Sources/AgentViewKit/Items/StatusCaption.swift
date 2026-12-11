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

/// A status of the kit as its symbol only, with no text, for the status slot
/// of a ``RowHeader``: the ``StatusGlyph`` of the status, with the one
/// animation rule of the status symbols.
///
/// The send state of a user message (``SendStateSymbol``), the status of
/// the MCP server of a ``ToolCallView`` that waits for the server, the
/// status of a step of a plan and the status of a compaction show this
/// view in the status column of their header line (the user, 2026-12-06). The
/// symbol is one accessibility element with the image trait. Its label is
/// the label of the status, and its accessibility hint is the detail of the
/// status. A status with no detail has no hint. The symbol shows no tooltip
/// (the user, 2026-12-10: "no help text in the UI").
struct StatusSymbol: View {
  /// The status to show.
  let status: EditorStatus

  /// The accessibility identifier of the symbol, or an empty string for
  /// none.
  let identifier: String

  var body: some View {
    StatusGlyph(status)
      .accessibilityElement()
      .accessibilityAddTraits(.isImage)
      .accessibilityLabel(status.label)
      .accessibilityIdentifier(identifier)
      .accessibilityHint(ifAny: status.detail)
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
