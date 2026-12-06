@testable import AgentViewKit
import AppKit
import EditorStyle
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

/// A code block in an agent message and a terminal show a command in one
/// chrome (the user, 2026-12-06): the two blocks have the same edges, the
/// title of the code block stands where the command of the terminal stands,
/// and the Copy button of the code block stands in the column
/// before the status column of the rows.
///
/// The test lays out one `ConversationView` with an agent message that holds
/// a shell code block and a terminal, in a window that is never ordered in
/// (``ControlProbe``), and reads the frames of the elements.
@MainActor @Suite struct BlockChromeConsistencyTests {
  /// The most distance between two edges that the test counts as one, in
  /// points. The frame of a symbol image is in whole points.
  static let tolerance: CGFloat = 1

  /// The size of the layout.
  static let size = CGSize(width: 420, height: 600)

  /// The command that the code block and the terminal show.
  static let command = "git status"

  /// The frames of the elements of the rows, by accessibility identifier.
  static func frames() async -> [String: CGRect] {
    let session = SessionModel.preview(transcript: [
      .user("Which files changed?"),
      .agent("I run this command:\n\n```sh\n\(command)\n```\n"),
      .terminal(command: command, output: "M README.md", exitCode: 0),
    ])
    return await ControlProbe.host(ConversationView(session: session), size: size) { hosting in
      var frames: [String: CGRect] = [:]
      for node in accessibilityNodes(of: hosting).flatMap({ accessibilitySubtree(of: $0) }) {
        if let id = accessibilityIdentifier(of: node), let frame = accessibilityFrame(of: node) {
          frames[id] = frame
        }
      }
      return frames
    }
  }

  /// The frame of the element with the identifier `id`.
  static func frame(_ id: String, in frames: [String: CGRect]) throws -> CGRect {
    try #require(frames[id], "\(id): \(frames.keys.sorted())")
  }

  /// The frame of the terminal tile.
  ///
  /// The terminal is the one child container of its row, so SwiftUI merges
  /// the two containers, and the identifier of the row
  /// (``ItemRow/identifier(for:)``) replaces ``TerminalView/identifier``.
  /// The row adds no padding around the tile, so the frame of the row is
  /// the frame of the tile.
  static func terminalFrame(in frames: [String: CGRect]) throws -> CGRect {
    let prefix = ItemRow.identifierPrefix + "terminal"
    let matches = frames.filter { $0.key == TerminalView.identifier || $0.key.hasPrefix(prefix) }
    try #require(matches.count == 1, "\(prefix): \(frames.keys.sorted())")
    return try #require(matches.first?.value)
  }

  /// A production change that fails this test: the code block stands in
  /// the inset of its message, so its leading edge is not the leading edge
  /// of a terminal.
  @Test func theCodeBlockHasTheLeadingEdgeOfATerminal() async throws {
    let frames = await Self.frames()
    let block = try Self.frame(CodeBlockView.identifier, in: frames)
    let terminal = try Self.terminalFrame(in: frames)

    #expect(abs(block.minX - terminal.minX) <= Self.tolerance, "block \(block) terminal \(terminal)")
  }

  /// A production change that fails this test: the code block stands in
  /// the inset of its message, so its trailing edge is not the trailing
  /// edge of a terminal.
  @Test func theCodeBlockHasTheTrailingEdgeOfATerminal() async throws {
    let frames = await Self.frames()
    let block = try Self.frame(CodeBlockView.identifier, in: frames)
    let terminal = try Self.terminalFrame(in: frames)

    #expect(abs(block.maxX - terminal.maxX) <= Self.tolerance, "block \(block) terminal \(terminal)")
  }

  /// A production change that fails this test: the title of the code block
  /// starts at another x than the command of a terminal, as when the block
  /// stands in the inset of its message.
  @Test func theTitleOfTheCodeBlockStartsAtTheCommandOfATerminal() async throws {
    let frames = await Self.frames()
    let title = try Self.frame(CodeBlockView.titleIdentifier, in: frames)
    let command = try Self.frame(TerminalView.commandIdentifier, in: frames)

    #expect(abs(title.minX - command.minX) <= Self.tolerance, "title \(title) command \(command)")
  }

  /// A production change that fails this test: the header of the code block
  /// is taller than the header of a terminal, as with a toolbar button that
  /// is taller than the symbols of a terminal header, so its title stands
  /// lower in its block than the command stands in a terminal.
  @Test func theTitleOfTheCodeBlockStandsAtTheHeightOfTheCommandOfATerminal() async throws {
    let frames = await Self.frames()
    let block = try Self.frame(CodeBlockView.identifier, in: frames)
    let title = try Self.frame(CodeBlockView.titleIdentifier, in: frames)
    let terminal = try Self.terminalFrame(in: frames)
    let command = try Self.frame(TerminalView.commandIdentifier, in: frames)
    // An accessibility frame is in screen points with y up, so the top of
    // a frame is its `maxY`.
    let titleDrop = block.maxY - title.midY
    let commandDrop = terminal.maxY - command.midY

    #expect(abs(titleDrop - commandDrop) <= Self.tolerance, "title \(titleDrop) command \(commandDrop)")
  }

  /// A production change that fails this test: the Copy button of the code
  /// block stands in no column, or stands in the status column of a
  /// terminal, so an icon that is no status stands where a status stands.
  @Test func theCopyButtonOfTheCodeBlockStandsInTheColumnBeforeTheStatusColumn() async throws {
    let frames = await Self.frames()
    let copy = try Self.frame(CodeBlockView.copyIdentifier, in: frames)
    let exit = try Self.frame(TerminalView.footerIdentifier, in: frames)
    let column = EditorStyle.defaultSymbolColumnWidth + EditorStyle.default.spacing.s

    #expect(abs(copy.midX - (exit.midX - column)) <= Self.tolerance, "copy \(copy) exit \(exit)")
  }

  // MARK: - The chrome rule of the height cache and the flat row

  /// The width at which the chrome rule measures a text part of one style,
  /// in the row of one entry.
  ///
  /// - Parameters:
  ///   - item: The entry of the row.
  ///   - isPart: Whether a text part is the part to read.
  /// - Returns: The width of the part.
  static func ruleWidth(
    of item: PreviewTranscriptItem, part isPart: (TranscriptTextPart.Style) -> Bool
  ) throws -> CGFloat {
    let entry = try #require(SessionModel.preview(transcript: [item]).transcript.first)
    var widths: [CGFloat] = []
    _ = TranscriptRowChrome.height(
      of: TranscriptRowContent(entry: entry, isExpanded: false), width: size.width,
      metrics: TranscriptRowMetrics.probe()
    ) { part, width in
      if isPart(part.style) { widths.append(width) }
      return .zero
    }
    try #require(widths.count == 1, "\(widths)")
    return try #require(widths.first)
  }

  /// A production change that fails this test: the chrome rule of a
  /// message keeps its code block in the inset of the message, so the
  /// height cache measures the code at another width than the view shows
  /// it, and a static row has another height than the live row.
  @Test func theRuleMeasuresTheCodeOfAMessageAtTheWidthOfTheOutputOfATerminal() throws {
    let code = try Self.ruleWidth(of: .agent("```sh\n\(Self.command)\n```\n")) {
      if case .code = $0 { true } else { false }
    }
    let output = try Self.ruleWidth(of: .terminal(command: Self.command, output: "M README.md", exitCode: 0)) {
      $0 == .output
    }

    #expect(code == output)
  }
}
