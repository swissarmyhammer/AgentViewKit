import AppKit
import EditorStyle
import EditorSwiftUI
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The status of a command output, a terminal and the MCP server of a tool
/// call: an icon at the trailing edge of the header line, as the status
/// symbol of a tool call row (the user, 2026-12-05).
///
/// Each test lays out the view in a window that is never ordered in
/// (``ControlProbe``), and reads the accessibility elements of the view.
@MainActor @Suite struct OutputStatusPlacementTests {
  /// The command of each output.
  static let command = "swift build"

  /// The output text of each output.
  static let output = "Building...\nBuild complete."

  /// The exit code of a command that failed.
  nonisolated static let failureExitCode = 1

  /// The exit code of a command that completed.
  nonisolated static let successExitCode = 0

  /// The name of the signal that stopped a process.
  nonisolated static let signal = "SIGINT"

  /// The full text of the exit status of a failed command.
  static let failureLabel = "Exit code \(failureExitCode)"

  /// The most distance between two midlines that the tests count as one
  /// line, in points. The accessibility frame of a symbol is in whole
  /// points.
  static let tolerance: CGFloat = 1

  /// The frames of the elements with the identifiers, in one layout of the
  /// view.
  ///
  /// - Parameters:
  ///   - identifiers: The accessibility identifiers of the elements.
  ///   - view: The view to lay out.
  /// - Returns: The frame of each element, or `nil` for an identifier that
  ///   no single element has.
  static func frames(of identifiers: [String], in view: some View) async -> [CGRect?] {
    await ControlProbe.host(view) { hosting in
      identifiers.map { identifier in
        let elements = accessibilityElements(identifiedAs: identifier, under: hosting, includingScrollAreas: true)
        return elements.count == 1 ? elements.first.flatMap(accessibilityFrame(of:)) : nil
      }
    }
  }

  /// A command output of ``command`` with an exit code.
  ///
  /// - Parameter exitCode: The exit code, or `nil` for none.
  /// - Returns: The view.
  static func commandOutput(exitCode: Int?) -> CommandOutputView {
    CommandOutputView(command: command, output: output, exitCode: exitCode)
  }

  /// A terminal of ``command`` with an exit code.
  ///
  /// - Parameter exitCode: The exit code, or `nil` while the command runs.
  /// - Returns: The view.
  /// - Throws: When the preview session holds no terminal.
  static func terminal(exitCode: Int?) throws -> TerminalView {
    let entry = try #require(
      PreviewFixtures.entry(.terminal(command: command, output: output, exitCode: exitCode), as: TerminalEntry.self))
    return TerminalView(entry: entry)
  }

  // MARK: - Command output

  /// A production change that fails this test: the exit status of a
  /// command output stands in a footer below the output.
  @Test func theExitStatusOfACommandOutputStandsOnTheHeaderLine() async throws {
    let frames = await Self.frames(
      of: [CommandOutputView.footerIdentifier, CommandOutputView.copyIdentifier],
      in: Self.commandOutput(exitCode: Self.failureExitCode))
    let status = try #require(frames[0])
    let copy = try #require(frames[1])

    #expect(abs(status.midY - copy.midY) <= Self.tolerance, "status \(status) copy \(copy)")
  }

  /// A production change that fails this test: the Copy button stands after
  /// the exit status, or the number of a failed exit stands between the two,
  /// so the status and the button are not in the columns of the other rows.
  @Test(arguments: [successExitCode, failureExitCode])
  func theExitStatusOfACommandOutputStandsInTheColumnAfterTheCopyButton(exitCode: Int) async throws {
    let frames = await Self.frames(
      of: [CommandOutputView.footerIdentifier, CommandOutputView.copyIdentifier],
      in: Self.commandOutput(exitCode: exitCode))
    let status = try #require(frames[0])
    let copy = try #require(frames[1])
    let column = EditorStyle.defaultSymbolColumnWidth + EditorStyle.default.spacing.s

    #expect(abs(status.midX - (copy.midX + column)) <= Self.tolerance, "status \(status) copy \(copy)")
  }

  /// A production change that fails this test: the exit status loses its
  /// full text as its accessibility label.
  @Test func theExitStatusOfACommandOutputHasItsFullTextAsItsLabel() async throws {
    let label = await ControlProbe.read(
      CommandOutputView.footerIdentifier, in: Self.commandOutput(exitCode: Self.failureExitCode),
      accessibilityLabel(of:))

    #expect(label == Self.failureLabel)
  }

  /// A production change that fails this test: the exit status loses the
  /// outcome as its accessibility value, so VoiceOver does not tell if the
  /// command failed. An element with no role shows no value.
  @Test(arguments: [(0, CommandOutputView.ExitOutcome.success), (1, .failure)])
  func theExitStatusOfACommandOutputHasTheOutcomeAsItsValue(
    exitCode: Int, outcome: CommandOutputView.ExitOutcome
  ) async throws {
    let value = await ControlProbe.read(
      CommandOutputView.footerIdentifier, in: Self.commandOutput(exitCode: exitCode), accessibilityValue(of:))

    #expect(value == outcome.label)
  }

  /// A production change that fails this test: the exit status has its
  /// full text as its tooltip (the user, 2026-12-10: "no help text in the
  /// UI"). Its label keeps the full text.
  @Test func theExitStatusOfACommandOutputHasNoTooltip() async throws {
    let hint = try #require(
      await ControlProbe.hint(
        of: CommandOutputView.footerIdentifier, in: Self.commandOutput(exitCode: Self.failureExitCode)))

    #expect(hint == nil)
  }

  /// A production change that fails this test: the exit code of a failed
  /// command has the full text of the exit status as its tooltip. Its label
  /// keeps the full text.
  @Test func theExitCodeOfACommandOutputHasNoTooltip() async throws {
    let hint = try #require(
      await ControlProbe.hint(
        of: CommandOutputView.exitCodeIdentifier, in: Self.commandOutput(exitCode: Self.failureExitCode)))

    #expect(hint == nil)
  }

  /// A production change that fails this test: the header of a failed
  /// terminal shows no number, or the number stands after the status
  /// symbol, so the symbol is not in the status column.
  @Test func theExitCodeOfAFailedTerminalStandsBeforeItsStatusSymbol() async throws {
    let frames = await Self.frames(
      of: [TerminalView.exitCodeIdentifier, TerminalView.footerIdentifier], in: try Self.terminal(exitCode: 1))
    let code = try #require(frames[0])
    let status = try #require(frames[1])

    #expect(code.maxX <= status.minX + Self.tolerance, "code \(code) status \(status)")
    #expect(abs(code.midY - status.midY) <= Self.tolerance, "code \(code) status \(status)")
  }

  /// A production change that fails this test: the header of a terminal
  /// that completed shows a number beside its check symbol.
  @Test func aSuccessfulTerminalShowsNoExitCode() async throws {
    let frames = await Self.frames(of: [TerminalView.exitCodeIdentifier], in: try Self.terminal(exitCode: 0))

    #expect(frames[0] == nil)
  }

  /// A production change that fails this test: the status symbol of a
  /// failed exit and of a successful one have two widths, as when the number
  /// of a failure is a part of the status, so the two do not stand in one
  /// column.
  @Test func theStatusSymbolOfEachExitStandsInOneColumn() async throws {
    let failure = try #require(
      await Self.frames(of: [TerminalView.footerIdentifier], in: try Self.terminal(exitCode: 1))[0])
    let success = try #require(
      await Self.frames(of: [TerminalView.footerIdentifier], in: try Self.terminal(exitCode: 0))[0])

    #expect(abs(failure.midX - success.midX) <= Self.tolerance, "failure \(failure) success \(success)")
  }

  // MARK: - Shown text

  /// A production change that fails this test: a failed exit status shows
  /// the full text, or no number.
  @Test func aFailedExitShowsTheNumberOnly() {
    #expect(TerminalView.ExitSummary.code(Self.failureExitCode).shownCode == "\(Self.failureExitCode)")
  }

  /// A production change that fails this test: a successful exit status
  /// shows a text beside its check symbol.
  @Test func aSuccessfulExitShowsNoText() {
    #expect(TerminalView.ExitSummary.code(Self.successExitCode).shownCode == nil)
  }

  /// A production change that fails this test: a stop by a signal or an
  /// exit with no code shows a text beside its symbol.
  @Test(arguments: [TerminalView.ExitSummary.signal(signal), .unknown])
  func anExitWithNoCodeShowsNoText(summary: TerminalView.ExitSummary) {
    #expect(summary.shownCode == nil)
  }

  // MARK: - Terminal

  /// A production change that fails this test: the exit status of a
  /// terminal stands in a footer below the output.
  @Test func theExitStatusOfATerminalStandsOnTheHeaderLine() async throws {
    let frames = await Self.frames(
      of: [TerminalView.footerIdentifier, TerminalView.commandIdentifier],
      in: try Self.terminal(exitCode: Self.failureExitCode))
    let status = try #require(frames[0])
    let command = try #require(frames[1])

    #expect(abs(status.midY - command.midY) <= Self.tolerance, "status \(status) command \(command)")
  }

  /// A production change that fails this test: the exit status of a
  /// terminal stands at the leading edge, not after the command.
  @Test func theExitStatusOfATerminalStandsAfterTheCommand() async throws {
    let frames = await Self.frames(
      of: [TerminalView.footerIdentifier, TerminalView.commandIdentifier],
      in: try Self.terminal(exitCode: Self.failureExitCode))
    let status = try #require(frames[0])
    let command = try #require(frames[1])

    #expect(status.minX >= command.maxX, "status \(status) command \(command)")
  }

  /// A production change that fails this test: the exit status of a
  /// terminal loses its full text as its accessibility label.
  @Test func theExitStatusOfATerminalHasItsFullTextAsItsLabel() async throws {
    let label = await ControlProbe.read(
      TerminalView.footerIdentifier, in: try Self.terminal(exitCode: Self.failureExitCode), accessibilityLabel(of:))

    #expect(label == Self.failureLabel)
  }

  /// A production change that fails this test: the exit status of a
  /// terminal has its full text as its tooltip. Its label keeps the full
  /// text.
  @Test func theExitStatusOfATerminalHasNoTooltip() async throws {
    let terminal = try Self.terminal(exitCode: Self.failureExitCode)

    let hint = try #require(await ControlProbe.hint(of: TerminalView.footerIdentifier, in: terminal))

    #expect(hint == nil)
  }

  /// A production change that fails this test: the command of a terminal
  /// has its text as its tooltip. Its label keeps the full text.
  @Test func theCommandOfATerminalHasNoTooltip() async throws {
    let terminal = try Self.terminal(exitCode: Self.failureExitCode)

    let hint = try #require(await ControlProbe.hint(of: TerminalView.commandIdentifier, in: terminal))

    #expect(hint == nil)
  }

  /// A production change that fails this test: the progress mark of a
  /// running terminal stands in a footer below the output.
  @Test func theProgressOfARunningTerminalStandsOnTheHeaderLine() async throws {
    let frames = await Self.frames(
      of: [TerminalView.progressIdentifier, TerminalView.commandIdentifier], in: try Self.terminal(exitCode: nil))
    let progress = try #require(frames[0])
    let command = try #require(frames[1])

    #expect(abs(progress.midY - command.midY) <= Self.tolerance, "progress \(progress) command \(command)")
  }

  /// A production change that fails this test: the progress mark of a
  /// running terminal stands at the leading edge, not after the command.
  @Test func theProgressOfARunningTerminalStandsAfterTheCommand() async throws {
    let frames = await Self.frames(
      of: [TerminalView.progressIdentifier, TerminalView.commandIdentifier], in: try Self.terminal(exitCode: nil))
    let progress = try #require(frames[0])
    let command = try #require(frames[1])

    #expect(progress.minX >= command.maxX, "progress \(progress) command \(command)")
  }

  // MARK: - MCP server status

  /// A production change that fails this test: the status of the MCP
  /// server of a tool call is a status label with a text, such as
  /// "Connecting", in place of the symbol only.
  @Test func theServerStatusOfAToolCallIsASymbolWithNoText() async throws {
    let role = try await Self.readServerStatus(accessibilityRole(of:))

    #expect(role == NSAccessibility.Role.image.rawValue)
  }

  /// A production change that fails this test: the symbol of the server
  /// status loses the label of its status, so VoiceOver reads nothing.
  @Test func theServerStatusOfAToolCallHasTheLabelOfItsStatus() async throws {
    let label = try await Self.readServerStatus(accessibilityLabel(of:))

    #expect(label == EditorStatus(MCPServerStatus.connecting).label)
  }

  /// Reads the server status element of a tool call that waits for a
  /// connecting server.
  ///
  /// - Parameter read: The read of the element.
  /// - Returns: What `read` returns, or `nil` when no single element has
  ///   the identifier of the status.
  /// - Throws: When the preview session holds no tool call.
  static func readServerStatus<Value>(_ read: (NSObject) -> Value) async throws -> Value? {
    let entry = try #require(
      PreviewFixtures.entry(.toolCall(title: "Search", kind: .search, status: .pending), as: ToolCallEntry.self))
    let view = ToolCallView(entry: entry).toolCallConnectionState { _ in .connecting }
    return await ControlProbe.read(ConnectionRow.statusIdentifier(for: .connecting), in: view, read)
  }
}
