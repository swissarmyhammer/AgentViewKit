@testable import AgentViewKit
import AppKit
import EditorStyle
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

/// The rows of a conversation stand in one set of columns (the user,
/// 2026-12-06): the header of each row starts at one leading edge, the status
/// symbol of each row stands in the last column at the trailing edge, and the
/// chevron, the Copy button or the priority of a row stands in the column
/// before it.
///
/// The test lays out one `ConversationView` with a user message, a thought, a
/// tool call, a terminal and a plan in a window that is never ordered in
/// (``ControlProbe``), and reads the frames of the elements.
@MainActor @Suite struct RowStatusColumnTests {
  /// The most distance between two edges that the test counts as one, in
  /// points. The frame of a symbol image is in whole points.
  static let tolerance: CGFloat = 1

  /// The size of the layout.
  static let size = CGSize(width: 420, height: 600)

  /// The text of the one entry of the plan.
  static let planText = "Rename the search function"

  /// The distance between the middles of two columns that stand side by side.
  static let columnStep = EditorStyle.defaultSymbolColumnWidth + EditorStyle.default.spacing.s

  /// The frames of the elements of the rows, by accessibility identifier.
  static func frames() async throws -> [String: CGRect] {
    let session = SessionModel.preview(transcript: [
      .user("Why does the checkout build fail?"),
      .thought("The error names the parser."),
      .toolCall(title: "Read Parser.swift", kind: .read, status: .completed),
      .terminal(command: "git status", output: "M README.md", exitCode: 0),
      .plan([PlanEntry(content: planText, priority: .high, status: .completed)]),
      .error(code: .internalError, message: "The agent stopped."),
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

  /// The frame of the one element whose identifier has `suffix`.
  static func frame(endingWith suffix: String, in frames: [String: CGRect]) throws -> CGRect {
    let matches = frames.filter { $0.key.hasSuffix(suffix) }
    try #require(matches.count == 1, "\(suffix): \(matches.keys.sorted())")
    return try #require(matches.first?.value)
  }

  /// A production change that fails this test: the Sent check of a user
  /// message and the exit status of a terminal stand in two columns, as when
  /// a message had a smaller inset than a tile, or a row with no chevron put
  /// its status at the far edge.
  @Test func theStatusSymbolOfEachRowStandsInOneColumn() async throws {
    let frames = try await Self.frames()
    let sent = try Self.frame(endingWith: "-send-state", in: frames)
    let exit = try Self.frame(endingWith: TerminalView.footerIdentifier, in: frames)

    #expect(abs(sent.midX - exit.midX) <= Self.tolerance, "sent \(sent) exit \(exit)")
  }

  /// A production change that fails this test: the status of the MCP
  /// server of a tool call stands before the chevron, out of the status
  /// column of the other rows.
  @Test func theServerStatusOfAToolCallStandsInTheStatusColumn() async throws {
    let session = SessionModel.preview(transcript: [
      .user("Search the docs."),
      .toolCall(title: "Search", kind: .search, status: .pending),
    ])
    let view = ConversationView(session: session).toolCallConnectionState { _ in .connecting }
    let frames = await ControlProbe.host(view, size: Self.size) { hosting in
      var frames: [String: CGRect] = [:]
      for node in accessibilityNodes(of: hosting).flatMap({ accessibilitySubtree(of: $0) }) {
        if let id = accessibilityIdentifier(of: node), let frame = accessibilityFrame(of: node) {
          frames[id] = frame
        }
      }
      return frames
    }
    let sent = try Self.frame(endingWith: "-send-state", in: frames)
    let server = try Self.frame(endingWith: ConnectionRow.statusIdentifier(for: .connecting), in: frames)

    #expect(abs(sent.midX - server.midX) <= Self.tolerance, "sent \(sent) server \(server)")
  }

  /// A production change that fails this test: the stroke of the edge of a
  /// row card has its middle on the edge of the card, so half of the stroke
  /// is out of the card. The frame of the row is then larger than the row,
  /// the list cuts the stroke at its side, and a row at the top of the list
  /// goes below the bar above it.
  @Test func theFrameOfEachRowIsInTheWidthOfTheList() async throws {
    let frames = try await Self.frames()
    let list = try #require(frames[ConversationLayout.listIdentifier], "\(frames.keys.sorted())")
    let rows = frames.filter { $0.key.hasPrefix(ItemRow.identifierPrefix) }
    try #require(!rows.isEmpty, "\(frames.keys.sorted())")

    for (key, row) in rows {
      #expect(row.minX >= list.minX && row.maxX <= list.maxX, "\(key) \(row) list \(list)")
    }
  }

  /// A production change that fails this test: the error symbol of an error
  /// row stands in the leading symbol column, so a status stands at the left
  /// and the status column of the row is empty.
  @Test func theErrorSymbolOfAnErrorRowStandsInTheStatusColumn() async throws {
    let frames = try await Self.frames()
    let sent = try Self.frame(endingWith: "-send-state", in: frames)
    let error = try Self.frame(endingWith: ErrorView.statusIdentifier, in: frames)
    let title = try Self.frame(endingWith: ErrorView.identifier, in: frames)

    #expect(abs(error.midX - sent.midX) <= Self.tolerance, "error \(error) sent \(sent)")
    #expect(abs(error.midY - title.midY) <= Self.tolerance, "error \(error) title \(title)")
  }

  /// A production change that fails this test: a chevron, a Copy button or
  /// an empty column stands after the status symbol, so the status is not at
  /// the trailing edge of the content of the row.
  @Test func theStatusSymbolStandsInTheLastColumnOfTheRow() async throws {
    let frames = try await Self.frames()
    let exit = try Self.frame(endingWith: TerminalView.footerIdentifier, in: frames)
    let terminal = try Self.frame(
      endingWith: "", in: frames.filter { $0.key.hasPrefix(ItemRow.identifierPrefix + "terminal") })
    let lastColumn =
      terminal.maxX - EditorStyle.default.tile.padding - EditorStyle.defaultSymbolColumnWidth / 2

    #expect(abs(exit.midX - lastColumn) <= Self.tolerance, "exit \(exit) terminal \(terminal)")
  }

  /// A production change that fails this test: the chevron of a thought
  /// stands in the status column, at the trailing edge of the row.
  @Test func theChevronOfAThoughtStandsInTheColumnBeforeTheStatusColumn() async throws {
    let frames = try await Self.frames()
    let sent = try Self.frame(endingWith: "-send-state", in: frames)
    let chevron = try Self.frame(endingWith: "-toggle", in: frames.filter { $0.key.hasPrefix("reasoning-") })

    #expect(abs(chevron.midX - (sent.midX - Self.columnStep)) <= Self.tolerance, "sent \(sent) chevron \(chevron)")
  }

  /// A production change that fails this test: the plan has no row inset, or
  /// its status symbols stand before the text, so its header line does not
  /// start at the leading edge and its status does not end at the trailing
  /// edge of the other rows.
  ///
  /// The frame of a step of a plan goes from its symbol column to its status
  /// column. The title of a row stands one symbol column and one space after
  /// the leading edge of its header line.
  @Test func anEntryOfAPlanHasTheEdgesOfTheOtherRows() async throws {
    let frames = try await Self.frames()
    let role = try Self.frame(endingWith: MessageHeader.roleIdentifier, in: frames)
    let sent = try Self.frame(endingWith: "-send-state", in: frames)
    let entry = try Self.frame(
      endingWith: "-0", in: frames.filter { $0.key.hasPrefix(TaskListView.entryIdentifierPrefix) })
    let trailing = sent.midX + EditorStyle.defaultSymbolColumnWidth / 2

    #expect(abs(entry.minX - (role.minX - Self.columnStep)) <= Self.tolerance, "entry \(entry) role \(role)")
    #expect(abs(entry.maxX - trailing) <= Self.tolerance, "entry \(entry) sent \(sent)")
  }

  /// A production change that fails this test: the header of a plan has no
  /// symbol column, so its title starts at another x than the name of the
  /// sender of a message.
  @Test func theTitleOfAPlanStartsAtTheTitleXOfTheOtherRows() async throws {
    let frames = try await Self.frames()
    let role = try Self.frame(endingWith: MessageHeader.roleIdentifier, in: frames)
    let plan = try Self.frame(
      endingWith: "", in: frames.filter { $0.key.hasPrefix(TaskListView.planIdentifierPrefix) })

    #expect(abs(plan.minX - role.minX) <= Self.tolerance, "plan \(plan) role \(role)")
  }

  /// A production change that fails this test: a row kind has no card, or a
  /// card of another width, so the edges of the rows do not line up.
  @Test func eachRowHasACardOfOneWidth() async throws {
    let frames = try await Self.frames()
    let sent = try Self.frame(endingWith: "-send-state", in: frames)
    let exit = try Self.frame(endingWith: TerminalView.footerIdentifier, in: frames)
    let command = try Self.frame(endingWith: TerminalView.commandIdentifier, in: frames)
    let role = try Self.frame(endingWith: MessageHeader.roleIdentifier, in: frames)

    #expect(abs(command.minX - role.minX) <= Self.tolerance, "command \(command) role \(role)")
    #expect(abs(exit.midY - command.midY) <= Self.tolerance, "exit \(exit) command \(command)")
    #expect(abs(sent.midY - role.midY) <= Self.tolerance, "sent \(sent) role \(role)")
  }

  /// A production change that fails this test: the header of a user
  /// message starts at another leading edge than the title of a thought.
  @Test func theHeaderOfAMessageStartsAtTheEdgeOfTheOtherRows() async throws {
    let frames = try await Self.frames()
    let role = try Self.frame(endingWith: MessageHeader.roleIdentifier, in: frames)
    let thought = try Self.frame(endingWith: "-title", in: frames.filter { $0.key.hasPrefix("reasoning-") })

    #expect(abs(role.minX - thought.minX) <= Self.tolerance, "role \(role) thought \(thought)")
  }
}
