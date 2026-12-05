@testable import AgentViewKit
import AppKit
import EditorStyle
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

/// The rows of a conversation stand in one set of columns (the user,
/// 2026-12-05): the header of each row starts at one leading edge, the status
/// symbol of each row stands in one column, and the chevron of each row that
/// has one stands in the column after it.
///
/// The test lays out one `ConversationView` with a user message, a thought, a
/// tool call and a terminal in a window that is never ordered in
/// (``ControlProbe``), and reads the frames of the elements.
@MainActor @Suite struct RowStatusColumnTests {
  /// The most distance between two edges that the test counts as one, in
  /// points. The frame of a symbol image is in whole points.
  static let tolerance: CGFloat = 1

  /// The size of the layout.
  static let size = CGSize(width: 420, height: 600)

  /// The frames of the elements of the rows, by accessibility identifier.
  static func frames() async throws -> [String: CGRect] {
    let session = SessionModel.preview(transcript: [
      .user("Why does the checkout build fail?"),
      .thought("The error names the parser."),
      .toolCall(title: "Read Parser.swift", kind: .read, status: .completed),
      .terminal(command: "git status", output: "M README.md", exitCode: 0),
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
  /// server of a tool call stands after the chevron, out of the status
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

  /// A production change that fails this test: the chevron of a thought
  /// stands in another column than the empty disclosure column after a
  /// status, so a status symbol stands where a chevron stands in another
  /// row.
  @Test func theChevronOfAThoughtStandsInTheColumnAfterTheStatusColumn() async throws {
    let frames = try await Self.frames()
    let sent = try Self.frame(endingWith: "-send-state", in: frames)
    let chevron = try Self.frame(endingWith: "-toggle", in: frames.filter { $0.key.hasPrefix("reasoning-") })
    let column = EditorStyle.defaultSymbolColumnWidth + EditorStyle.default.spacing.s

    #expect(abs(chevron.midX - (sent.midX + column)) <= Self.tolerance, "sent \(sent) chevron \(chevron)")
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
