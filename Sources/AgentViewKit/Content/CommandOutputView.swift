import EditorStyle
import EditorSwiftUI
import EditorTheme
import SwiftUI

/// The output of a shell command or a job, as a text block (plan.md §9 F).
///
/// Use this view for command output that arrives as text with a command
/// label. An agent-owned terminal uses `TerminalView`. The output of an
/// `execute` tool call that has no terminal id comes to this view.
///
/// The view has three parts:
///
/// - A header line with the columns of each row (``RowHeader``): the symbol
///   of a command, the command as the title, the Copy button in the action
///   column, and the exit status in the status column, the last one (the
///   user, 2026-12-06). The exit code of a failure stands before the Copy
///   button. The full text ("Exit code 1") is the help tag and the
///   accessibility label of the status. When the exit code is `nil`, the
///   header shows no exit status. The Copy button writes the full output to
///   the pasteboard of the environment. See `EnvironmentValues.pasteboard`.
///
/// In a row card, such as the card of a tool call, the view is a section of
/// the card, in the whole width of the card. Alone, it is a card of its own
/// (``SwiftUI/View/rowCardSection(fill:)``).
/// - The output in a read-only EditorKit editor that grows to the height of
///   its text and wraps a long line to its width, with no scroll of its own,
///   so its host scrolls the view (`EditorView.sizedToContent()`).
///   ``ANSIText`` removes the escape sequences, and the editor
///   shows the SGR colors as EditorKit color runs. When the output has more
///   rows than the row limit, the editor shows only the last rows, and a
///   Show All button shows all rows.
///
/// Command output is terminal output, so the colors come from the terminal
/// palette of the EditorKit theme (`Theme.terminalPalette`), as in
/// ``TerminalView``.
///
/// In the row of an entry with a search hit, the output has the find marks
/// of the matched words of the hit (``TranscriptSearchMatches``).
public struct CommandOutputView: View {
  /// The accessibility identifier of the view.
  public static let identifier = "command-output"

  /// The accessibility identifier of the Copy button.
  public static let copyIdentifier = "command-output-copy"

  /// The accessibility identifier of the title of the header.
  public static let titleIdentifier = "command-output-title"

  /// The accessibility identifier of the exit code of a failure on the
  /// header line.
  public static let exitCodeIdentifier = "command-output-exit-code"

  /// The accessibility identifier of the text that tells how many rows show.
  public static let capIdentifier = "command-output-cap"

  /// The accessibility identifier of the Show All button.
  public static let showAllIdentifier = "command-output-show-all"

  /// The accessibility identifier of the exit status on the header line.
  /// The name keeps the word "footer" from the time when the status was
  /// below the output.
  public static let footerIdentifier = "command-output-exit"

  /// The number of rows that the view shows before the user selects Show
  /// All, when the host gives no row limit.
  public static let defaultRowLimit = 200

  /// The exit code of a command that completed.
  static let successExitCode = 0

  /// The title and the help text of the Copy button.
  private static var copyTitle: String { String(localized: "Copy output", bundle: .module) }

  /// The result of a command, from its exit code.
  public enum ExitOutcome: Equatable, Sendable {
    /// The command completed. Its exit code is zero.
    case success
    /// The command failed. Its exit code is not zero.
    case failure

    /// Makes the outcome of `exitCode`.
    ///
    /// - Parameter exitCode: The exit code of the command, or `nil` when
    ///   the command has no exit code.
    /// - Returns: `nil` when `exitCode` is `nil`.
    public init?(exitCode: Int?) {
      guard let exitCode else { return nil }
      self = exitCode == CommandOutputView.successExitCode ? .success : .failure
    }

    /// The text that VoiceOver reads as the value of the exit status.
    public var label: String {
      switch self {
      case .success: String(localized: "Succeeded", bundle: .module)
      case .failure: String(localized: "Failed", bundle: .module)
      }
    }

    /// The symbol of the outcome: the EditorKit status symbol of the command
    /// (`EditorSymbol.Status.init(_:)`), which gives the exit status its
    /// symbol name and its tone.
    var symbol: EditorSymbol {
      .status(EditorSymbol.Status(self))
    }
  }

  /// The rows of an output that the view shows.
  ///
  /// A row is the text between two newline characters. A newline at the end
  /// of the output does not start a row.
  public struct VisibleRows: Equatable, Sendable {
    /// The text of the rows that show.
    public let text: String
    /// The number of rows in the output.
    public let totalCount: Int
    /// The number of rows at the start of the output that do not show.
    public let hiddenCount: Int
    /// The number of UTF-8 bytes of the rows that do not show, with their
    /// newline characters: the byte offset in the output where ``text``
    /// starts.
    let hiddenByteCount: Int

    /// The number of rows that show.
    public var visibleCount: Int { totalCount - hiddenCount }

    /// Whether some rows do not show.
    public var isCapped: Bool { hiddenCount > 0 }

    /// Makes the last rows of `output`.
    ///
    /// - Parameters:
    ///   - output: The full output.
    ///   - limit: The largest number of rows that show. A value below one
    ///     shows one row.
    public init(output: String, limit: Int) {
      var rows = output.split(separator: "\n", omittingEmptySubsequences: false)
      if rows.count > 1, rows.last?.isEmpty == true {
        rows.removeLast()
      }
      let visible = max(limit, 1)
      totalCount = output.isEmpty ? 0 : rows.count
      hiddenCount = max(totalCount - visible, 0)
      hiddenByteCount = rows.prefix(hiddenCount).reduce(0) { $0 + $1.utf8.count + 1 }
      text = hiddenCount == 0 ? output : rows.suffix(visible).joined(separator: "\n")
    }
  }

  /// The command that made the output, or `nil`.
  let command: String?
  /// The full output.
  let output: String
  /// The exit code of the command, or `nil`.
  let exitCode: Int?
  /// The number of rows that show before the user selects Show All.
  let rowLimit: Int
  /// The model that the host gives, or `nil` when the view keeps its own.
  let suppliedModel: EditorModel?
  /// The place of the view.
  let place: Place

  /// The place of a ``CommandOutputView``.
  enum Place: Sendable {
    /// The view stands alone: its header shows the command, and the exit
    /// status of each outcome.
    case alone

    /// The view is a section of a tool call. The header of the call shows
    /// the command and the status of the call. Thus the header of the
    /// section shows a fixed title, and only the exit status of a failure,
    /// with its exit code (the user, 2026-12-06).
    case toolCall
  }

  /// Whether the user selected Show All.
  @State private var showsAll = false
  /// The model that the view keeps when the host gives no model.
  @State private var ownModel = OwnModelSlot()

  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.pasteboard) private var pasteboard

  /// Makes the view.
  ///
  /// - Parameters:
  ///   - command: The command that made the output, or `nil`.
  ///   - output: The full output.
  ///   - exitCode: The exit code of the command, or `nil` when the command
  ///     has no exit code yet.
  ///   - rowLimit: The number of rows that show before the user selects
  ///     Show All.
  ///   - model: The model of the editor, or `nil` to keep an own model. The
  ///     view makes the model read-only and sets its text.
  public init(
    command: String?,
    output: String,
    exitCode: Int?,
    rowLimit: Int = CommandOutputView.defaultRowLimit,
    model: EditorModel? = nil
  ) {
    self.init(command: command, output: output, exitCode: exitCode, rowLimit: rowLimit, model: model, place: .alone)
  }

  /// Makes the view for a place.
  ///
  /// - Parameters:
  ///   - command: The command that made the output, or `nil`.
  ///   - output: The full output.
  ///   - exitCode: The exit code of the command, or `nil` when the command
  ///     has no exit code yet.
  ///   - rowLimit: The number of rows that show before the user selects
  ///     Show All.
  ///   - model: The model of the editor, or `nil` to keep an own model.
  ///   - place: The place of the view.
  init(
    command: String?, output: String, exitCode: Int?, rowLimit: Int = CommandOutputView.defaultRowLimit,
    model: EditorModel? = nil, place: Place
  ) {
    self.command = command
    self.output = output
    self.exitCode = exitCode
    self.rowLimit = rowLimit
    self.suppliedModel = model
    self.place = place
  }

  /// The header with the command and the exit status, and the rows of the output that show.
  public var body: some View {
    let shown = TerminalOutput(
      output: output, palette: editorTheme.terminalPalette,
      limit: showsAll ? Int.max : rowLimit)
    let rows = shown.rows
    let model = suppliedModel ?? ownModel.model(text: rows.text)
    ContentTileStack {
      header
    } body: {
      if rows.isCapped {
        capRow(rows)
      }
      OutputTextArea(model: model, output: shown)
    }
    .terminalBlock()
    .accessibilityElement(children: .contain)
    .accessibilityLabel(accessibilityLabel)
    .accessibilityIdentifier(Self.identifier)
    .rowCardSectionOutset()
    .onChange(of: shown, initial: true) {
      model.syncReadOnly(to: rows.text, colorRuns: shown.colorRuns)
    }
  }

  /// The label that VoiceOver reads for the view.
  var accessibilityLabel: String {
    if let exitCode {
      String(localized: "Command output, exit \(exitCode)", bundle: .module)
    } else {
      String(localized: "Command output", bundle: .module)
    }
  }

  /// The title of the header of an output with no command, and of an
  /// output in a tool call.
  static var untitledTitle: String { String(localized: "Command output", bundle: .module) }

  /// The exit status that the header shows, or `nil` for none: the status
  /// of each exit code of a view that stands alone, and only the status of a
  /// failure in a tool call.
  var shownExit: TerminalView.ExitSummary? {
    guard let exitCode else { return nil }
    let summary = TerminalView.ExitSummary.code(exitCode)
    return place == .toolCall && summary.outcome != .failure ? nil : summary
  }

  /// The header line (``RowHeader``): the symbol of a command, the command,
  /// the exit code of a failure, the Copy button and the exit status.
  private var header: some View {
    let shownCommand = place == .alone ? command : nil
    return RowHeader {
      EditorSymbolImage(.tool(.execute))
    } title: {
      RowTitle(shownCommand ?? Self.untitledTitle, look: shownCommand == nil ? .secondary : .primary)
        .accessibilityIdentifier(Self.titleIdentifier)
    } detail: {
      if let shownExit {
        OutputExitCode(summary: shownExit, identifier: Self.exitCodeIdentifier)
      }
    } action: {
      RowToolButton(Self.copyTitle, systemImage: AgentSymbol.copy) {
        pasteboard.copyText(output)
      }
      .accessibilityIdentifier(Self.copyIdentifier)
    } status: {
      if let shownExit {
        OutputExitLabel(summary: shownExit, identifier: Self.footerIdentifier)
      }
    }
  }

  /// The row that tells how many rows show, with the Show All button.
  ///
  /// - Parameter rows: The rows that show.
  /// - Returns: The row.
  private func capRow(_ rows: VisibleRows) -> some View {
    OutputCapRow(
      rows: rows, capIdentifier: Self.capIdentifier,
      showAllIdentifier: Self.showAllIdentifier
    ) {
      showsAll = true
    }
  }
}

#Preview("Command output") {
  CommandOutputView(
    command: PreviewFixtures.lintCommand, output: PreviewFixtures.lintOutput,
    exitCode: PreviewFixtures.failingExitCode)
}
