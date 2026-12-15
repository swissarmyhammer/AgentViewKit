import EditorStyle
import EditorSwiftUI
import EditorTheme
import SwiftUI

/// The row that tells how many rows of an output show, with a Show All
/// button: an EditorKit `EditorToolbarButton`, which shows its symbol alone
/// when the row has no room for its caption.
///
/// ``CommandOutputView`` and ``TerminalView`` show this row when the output
/// has more rows than the row limit.
struct OutputCapRow: View {
  /// The symbol of the Show All button.
  static let showAllSymbol = AgentSymbol.showAll

  /// The rows that show.
  let rows: CommandOutputView.VisibleRows
  /// The accessibility identifier of the text.
  let capIdentifier: String
  /// The accessibility identifier of the Show All button.
  let showAllIdentifier: String
  /// The action of the Show All button.
  let showAll: @MainActor () -> Void

  @Environment(\.editorStyle) private var editorStyle
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.themeSecondary) private var themeSecondary

  var body: some View {
    HStack(spacing: editorStyle.spacing.s) {
      Text(
        String(
          localized: "Showing the last \(rows.visibleCount) of \(rows.totalCount) lines",
          bundle: .module)
      )
        .font(editorTheme.font(for: .ui, style: .caption))
        .foregroundStyle(themeSecondary)
        .accessibilityIdentifier(capIdentifier)
      Spacer(minLength: editorStyle.spacing.s)
      EditorToolbarButton(
        String(localized: "Show all \(rows.totalCount) lines", bundle: .module),
        systemImage: Self.showAllSymbol, action: showAll
      )
        .accessibilityIdentifier(showAllIdentifier)
    }
  }
}

/// The status that shows how a command exited, in the status column of the
/// header line of its output (``RowHeader``): the status symbol in the tone
/// of the outcome, with no text (the user, 2026-12-06).
///
/// ``CommandOutputView`` and ``TerminalView`` show this status. The symbol is
/// the ``StatusGlyph`` of each status of the kit, in the tone of the
/// EditorKit status of the outcome, and in the neutral tone for an unknown
/// outcome. The exit code of a failure stands in the detail slot of the
/// header line (``OutputExitCode``).
///
/// The status is one accessibility element. Its label and its help tag are
/// the full text, such as "Exit code 1". Its value is the outcome.
struct OutputExitLabel: View {
  /// The exit status to show.
  let summary: TerminalView.ExitSummary

  /// The accessibility identifier of the status.
  let identifier: String

  var body: some View {
    StatusGlyph(
      systemImage: summary.symbolName, tone: summary.outcome?.symbol.tone ?? .neutral,
      isDone: summary.outcome == .success
    )
    // One static-text element, as EditorKit `EditorStatusLabel`: an element
    // with no role shows no accessibility value.
    .accessibilityElement(children: .ignore)
    .accessibilityAddTraits(.isStaticText)
    .accessibilityLabel(summary.label)
    .accessibilityValue(summary.outcome?.label ?? "")
    .accessibilityIdentifier(identifier)
    .help(summary.label)
  }
}

/// The exit code of a command that failed, such as "1", in the detail slot
/// of the header line of its output (``RowHeader``). A success, a stop by a
/// signal and an exit with no code show no number
/// (``TerminalView/ExitSummary/shownCode``).
///
/// The number is one accessibility element with the full text of the exit
/// status as its label.
struct OutputExitCode: View {
  /// The exit status.
  let summary: TerminalView.ExitSummary

  /// The accessibility identifier of the number.
  let identifier: String

  var body: some View {
    if let code = summary.shownCode {
      RowDetail(Text(verbatim: code))
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel(summary.label)
        .accessibilityIdentifier(identifier)
        .help(summary.label)
    }
  }
}

#Preview("Output cut to its last rows") {
  OutputCapRow(
    rows: PreviewFixtures.cappedOutputRows, capIdentifier: CommandOutputView.capIdentifier,
    showAllIdentifier: CommandOutputView.showAllIdentifier, showAll: {})
}

#Preview("Exit code 0, a failing exit code, and a stop by a signal") {
  VStack(alignment: .leading) {
    ForEach(PreviewFixtures.exitSummaries, id: \.label) { summary in
      RowHeader {
        EditorSymbolImage(.tool(.execute))
      } title: {
        RowTitle(summary.label)
      } detail: {
        OutputExitCode(summary: summary, identifier: CommandOutputView.exitCodeIdentifier)
      } status: {
        OutputExitLabel(summary: summary, identifier: CommandOutputView.footerIdentifier)
      }
    }
  }
}

/// The text area of an output: the EditorKit editor of the rows that show,
/// or their static form in a moving thread row (card ^9ync5h3).
///
/// ``CommandOutputView`` and ``TerminalView`` show their output in this
/// area. A right click on the output gives the menu of the row, not the
/// text menu of AppKit (D108, D193 (f)). In the static form of a thread
/// row, an output in the plain text color shows the picture that the
/// height cache drew of it (``picturePart``). An output with other colors,
/// such as ANSI colors, shows in SwiftUI `Text`, with its colors: the
/// EditorKit picture of code draws no color run.
struct OutputTextArea: View {
  /// The model of the editor.
  let model: EditorModel

  /// The rows of the output that show, and their color runs.
  let output: TerminalOutput

  /// The search mark of the row around the view, or `nil`.
  @Environment(\.transcriptSearchMark) private var searchMark

  @Environment(\.editorTheme) private var editorTheme

  /// The text part of the picture of the output: the rows that show, when
  /// the picture draws them in the colors of the editor, else `nil`.
  ///
  /// The parser gives each run with no SGR color the default foreground of
  /// the terminal palette (``ANSIText``). The picture draws the text in the
  /// editor foreground of the theme. So the output has a picture when each
  /// run has the default foreground and no background, and that foreground
  /// is the editor foreground.
  var picturePart: TranscriptTextPart? {
    let plain = editorTheme.terminalPalette[.foreground]
    guard plain == editorTheme.editorForeground,
      output.colorRuns.allSatisfy({ $0.foreground == plain && $0.background == nil })
    else { return nil }
    return TranscriptTextPart(text: output.rows.text, style: .output)
  }

  var body: some View {
    StaticEditorSlot(picturePart: picturePart, model: model) {
      EditorView(model: model)
        .editorTextMenu(.ancestor)
        .sizedToContent()
        .transcriptSearchMarks(searchMark)
    } still: {
      StaticCodeText(StaticCodeText.colored(output.rows.text, runs: output.colorRuns))
    }
  }
}
