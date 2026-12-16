#if DEBUG
  import AgentViewKit
  import AgentViewKitTestSupport
  import EditorSwiftUI
  import EditorTestSupport
  import Foundation
  import FoundationModelsACPClient
  import SwiftUI
  import Testing

  /// Hosted tests of one ``TerminalView`` over a `TerminalEntry` of a scripted
  /// session. `SessionEntryRowsHostedTests` tests the terminal rows of the
  /// thread.
  ///
  /// The view syncs the editor model in a change action that runs with the
  /// update, so one render pass after the mount, or after a press, gives the
  /// text that the test reads.
  @Suite(.serialized, .hostedSerially) @MainActor struct TerminalViewHostedTests {
    /// The command in the header.
    static let command = "npm test"
    /// The working directory in the header.
    static let cwd = "/Users/dev/project"
    /// The exit code of a command that failed.
    nonisolated static let failureExitCode = 2
    /// The exit code of a command that completed.
    nonisolated static let successExitCode = 0
    /// The signal that stopped a command.
    nonisolated static let signal = "SIGTERM"
    /// The row limit of the capped view in the tests.
    static let rowLimit = 3
    /// The number of lines in the long output.
    static let longLineCount = 10
    /// The `command` and `cwd` members of a `terminal_update`.
    static let headerFields = #""command": "\#(command)", "cwd": "\#(cwd)""#

    /// The `output` member of a `terminal_update`.
    ///
    /// - Parameter data: The bytes of the output.
    /// - Returns: The JSON member.
    static func outputField(_ data: Data) -> String {
      #""output": {"data": "\#(data.base64EncodedString())"}"#
    }

    /// The `output` member of a `terminal_update` with UTF-8 text.
    ///
    /// - Parameter text: The output text.
    /// - Returns: The JSON member.
    static func outputField(_ text: String) -> String {
      outputField(Data(text.utf8))
    }

    /// The first terminal entry of a session model.
    ///
    /// - Parameter model: The session model.
    /// - Returns: The entry, or `nil` while the model has no terminal entry.
    static func firstTerminal(in model: SessionModel) -> TerminalEntry? {
      model.transcript.lazy.compactMap { entry -> TerminalEntry? in
        if case .terminal(let terminal) = entry { terminal } else { nil }
      }.first
    }

    /// Opens a scripted session and sends one `terminal_update`.
    ///
    /// - Parameter fields: The other members of the update, as JSON members.
    /// - Returns: The session and the terminal entry.
    /// - Throws: The error of the transport.
    static func openTerminal(_ fields: String) async throws -> (ScriptedSession, TerminalEntry) {
      try await ScriptedSession.openWithEntry(
        update: SessionEntryRowsHostedTests.terminalUpdate(fields), lookingUp: firstTerminal(in:))
    }

    // MARK: - Header

    @Test func theHeaderShowsTheCommandAndTheWorkingDirectory() async throws {
      let (session, terminal) = try await Self.openTerminal(Self.headerFields)
      defer { session.close() }
      let harness = HostedViewHarness(TerminalView(entry: terminal))
      defer { harness.close() }
      harness.render()

      #expect(
        harness.element(identifier: TerminalView.identifier)?.label == "Terminal, \(Self.command)")
      #expect(harness.element(identifier: TerminalView.commandIdentifier)?.label == Self.command)
      let chip = harness.element(identifier: TerminalView.cwdIdentifier)
      #expect(chip?.value == Self.cwd)
      #expect(chip?.label?.hasPrefix("project") == true)
    }

    @Test func theWorkingDirectoryIsTheFolderChipAtAnyWidthAndTheHeaderKeepsOneHeight() async throws {
      let (session, terminal) = try await Self.openTerminal(Self.headerFields)
      defer { session.close() }
      let (bare, bareTerminal) = try await Self.openTerminal(Self.outputField("ok"))
      defer { bare.close() }

      func header(of entry: TerminalEntry, width: CGFloat) -> (chip: CGRect?, header: CGRect?, text: [String]) {
        let harness = HostedViewHarness(size: CGSize(width: width, height: 300)) { TerminalView(entry: entry) }
        defer { harness.close() }
        harness.render()
        let text = harness.accessibilityElements().filter {
          $0.identifier != TerminalView.cwdIdentifier && $0.value != Self.cwd
            && $0.label?.hasPrefix("agentAttachment") != true && $0.label?.contains(Self.cwd) == true
        }.compactMap(\.label)
        return (
          harness.frame(identifier: TerminalView.cwdIdentifier), harness.frame(identifier: TerminalView.commandIdentifier),
          text
        )
      }

      let wide = header(of: terminal, width: 640)
      let narrow = header(of: terminal, width: 110)
      let without = header(of: bareTerminal, width: 640)
      let chipWide = try #require(wide.chip)
      let chipNarrow = try #require(narrow.chip)
      #expect(chipWide.width > chipWide.height, "wide: the chip shows its name")
      #expect(chipNarrow.width <= chipNarrow.height + 1, "narrow: the chip is the symbol alone")
      #expect(wide.text.isEmpty && narrow.text.isEmpty, "no text of the path beside the chip")
      #expect(abs((wide.header?.height ?? 0) - (without.header?.height ?? 1)) <= 1, "the command line has one height")
    }

    @Test func aTerminalWithNoCommandShowsAPlaceholderAndNoWorkingDirectory() async throws {
      let (session, terminal) = try await Self.openTerminal(Self.outputField("ok"))
      defer { session.close() }
      let harness = HostedViewHarness(TerminalView(entry: terminal))
      defer { harness.close() }
      harness.render()

      #expect(harness.element(identifier: TerminalView.identifier)?.label == "Terminal")
      #expect(harness.element(identifier: TerminalView.commandIdentifier)?.label == "Terminal")
      #expect(harness.element(identifier: TerminalView.cwdIdentifier) == nil)
    }

    // MARK: - Output

    @Test func theEditorShowsTheOutputWithNoEscapeSequences() async throws {
      let escape = ANSIFixtures.escape
      let (session, terminal) = try await Self.openTerminal(
        Self.outputField("\(escape)[31mred\(escape)[0m\n\(escape)[2Kdone"))
      defer { session.close() }
      let model = EditorModel("")
      let harness = HostedViewHarness(TerminalView(entry: terminal, model: model))
      defer { harness.close() }
      harness.render()

      #expect(model.text == "red\ndone")
      #expect(model.isReadOnly)
    }

    @Test func theEditorGetsTheColorRunsOfTheOutputFromTheTerminalPalette() async throws {
      let escape = ANSIFixtures.escape
      let (session, terminal) = try await Self.openTerminal(
        Self.outputField("\(escape)[31mred\(escape)[0m ok"))
      defer { session.close() }
      let model = EditorModel("")
      let harness = HostedViewHarness(
        TerminalView(entry: terminal, model: model).editorTheme(DistinctRolesTheme()))
      defer { harness.close() }
      harness.render()

      #expect(
        model.colorRuns == [
          ANSIFixtures.ansiRun(0..<3, ANSIFixtures.redIndex), ANSIFixtures.foregroundRun(3..<6),
        ])
    }

    @Test func invalidUTF8OutputShowsReplacementCharacters() async throws {
      let (session, terminal) = try await Self.openTerminal(
        Self.outputField(Data([0x61, 0xC3, 0x28])))
      defer { session.close() }
      let model = EditorModel("")
      let harness = HostedViewHarness(TerminalView(entry: terminal, model: model))
      defer { harness.close() }
      harness.render()

      #expect(model.text == "a\u{FFFD}(")
    }

    @Test func longOutputShowsTheCapAndShowAllExpandsIt() async throws {
      let lines = (1...Self.longLineCount).map { "line \($0)" }
      let (session, terminal) = try await Self.openTerminal(
        Self.outputField(lines.joined(separator: "\n")))
      defer { session.close() }
      let model = EditorModel("")
      let harness = HostedViewHarness(
        TerminalView(entry: terminal, rowLimit: Self.rowLimit, model: model))
      defer { harness.close() }
      harness.render()

      #expect(
        harness.element(identifier: TerminalView.capIdentifier)?.label
          == "Showing the last \(Self.rowLimit) of \(Self.longLineCount) lines")
      #expect(model.text == lines.suffix(Self.rowLimit).joined(separator: "\n"))

      try harness.perform(.press, on: TerminalView.showAllIdentifier)

      #expect(model.text == lines.joined(separator: "\n"))
      #expect(harness.element(identifier: TerminalView.capIdentifier) == nil)
    }

    // MARK: - Footer

    @Test func anExitReplacesTheProgressWithTheExitCode() async throws {
      let (session, terminal) = try await Self.openTerminal(Self.headerFields)
      defer { session.close() }
      let harness = HostedViewHarness(TerminalView(entry: terminal))
      defer { harness.close() }
      harness.render()
      #expect(harness.element(identifier: TerminalView.progressIdentifier) != nil)
      #expect(harness.element(identifier: TerminalView.footerIdentifier) == nil)

      try await session.sendUpdate(
        SessionEntryRowsHostedTests.terminalUpdate(
          #""exitStatus": {"exitCode": \#(Self.failureExitCode)}"#))
      await harness.renderAfter { terminal.exitStatus != nil }

      let footer = harness.element(identifier: TerminalView.footerIdentifier)
      #expect(footer?.label == "Exit code \(Self.failureExitCode)")
      #expect(footer?.value == CommandOutputView.ExitOutcome.failure.label)
      #expect(harness.element(identifier: TerminalView.progressIdentifier) == nil)
    }

    @Test func theFooterShowsTheSignal() async throws {
      let (session, terminal) = try await Self.openTerminal(
        #""exitStatus": {"signal": "\#(Self.signal)"}"#)
      defer { session.close() }
      let harness = HostedViewHarness(TerminalView(entry: terminal))
      defer { harness.close() }
      harness.render()

      let footer = harness.element(identifier: TerminalView.footerIdentifier)
      #expect(footer?.label == "Stopped by \(Self.signal)")
      #expect(footer?.value == CommandOutputView.ExitOutcome.failure.label)
    }

    @Test func anExitWithNoCodeAndNoSignalShowsExited() async throws {
      let (session, terminal) = try await Self.openTerminal(#""exitStatus": {}"#)
      defer { session.close() }
      let harness = HostedViewHarness(TerminalView(entry: terminal))
      defer { harness.close() }
      harness.render()

      #expect(harness.element(identifier: TerminalView.footerIdentifier)?.label == "Exited")
      #expect(harness.element(identifier: TerminalView.progressIdentifier) == nil)
    }

    @Test(arguments: [
      (successExitCode as Int?, nil as String?, TerminalView.ExitSummary.code(successExitCode)),
      (failureExitCode, nil, .code(failureExitCode)),
      (failureExitCode, signal, .signal(signal)),
      (nil, nil, .unknown),
    ])
    func eachExitStatusHasItsSummary(
      code: Int?, signal: String?, expected: TerminalView.ExitSummary
    ) {
      #expect(TerminalView.ExitSummary(code: code, signal: signal) == expected)
    }

    @Test func theSummariesHaveTheirOutcomesAndLabels() {
      #expect(TerminalView.ExitSummary.code(Self.successExitCode).outcome == .success)
      #expect(TerminalView.ExitSummary.code(Self.failureExitCode).outcome == .failure)
      #expect(TerminalView.ExitSummary.signal(Self.signal).outcome == .failure)
      #expect(TerminalView.ExitSummary.unknown.outcome == nil)
      #expect(TerminalView.ExitSummary.unknown.label == "Exited")
    }
  }
#endif
