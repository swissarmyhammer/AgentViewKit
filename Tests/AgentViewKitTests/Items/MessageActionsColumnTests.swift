// The frame checks of the tool buttons of a message.
import AppKit
import EditorStyle
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The tool buttons in the footer of a message stand in the symbol columns
/// of the header line of the message (the user, 2026-12-06): the first
/// button below the symbol of the sender, each two buttons one column step
/// apart, and the bottom inset of the card below the line of the buttons.
///
/// The test lays out one `ConversationView` with one agent message and the
/// footer of ``MessageActions`` in a window that is never ordered in
/// (``ControlProbe``), and reads the frames of the elements.
@MainActor @Suite struct MessageActionsColumnTests {
  /// The most distance between two edges that the test counts as one, in
  /// points: a 1x screen snaps a frame to a whole point.
  static let tolerance: CGFloat = 1

  /// The size of the layout.
  static let size = CGSize(width: 420, height: 400)

  /// The distance between the middles of two columns that stand side by side.
  static let columnStep = EditorStyle.defaultSymbolColumnWidth + EditorStyle.default.spacing.s

  /// The frames of the elements of the message, by accessibility identifier.
  static func frames() async -> [String: CGRect] {
    // One message, so each identifier names one element.
    let session = SessionModel.preview(transcript: [.agent("The parser fails on an empty line.")])
    let view = ConversationView(session: session)
      .messageFooter { entry in MessageActions(entry: entry) }
    return await ControlProbe.host(view, size: size) { hosting in
      var frames: [String: CGRect] = [:]
      for node in accessibilityNodes(of: hosting).flatMap({ accessibilitySubtree(of: $0) }) {
        if let id = accessibilityIdentifier(of: node), let frame = accessibilityFrame(of: node) {
          frames[id] = frame
        }
      }
      return frames
    }
  }

  /// The frames of the buttons of the message, from the leading edge.
  static func agentButtons(in frames: [String: CGRect]) throws -> [CGRect] {
    let buttons = MessageActions.Action.allCases.compactMap { frames[$0.identifier] }
      .sorted { $0.midX < $1.midX }
    try #require(buttons.count > 1, "\(frames.keys.sorted())")
    return buttons
  }

  /// The frame of the name of the sender of the agent message.
  static func agentRole(in frames: [String: CGRect]) throws -> CGRect {
    try #require(frames[MessageHeader.roleIdentifier], "\(frames.keys.sorted())")
  }

  /// A production change that fails this test: the first button does not
  /// start where the symbol of the sender and the text of the message
  /// start, at the leading edge of the symbol column.
  @Test func theFirstButtonStandsInTheSymbolColumnOfTheHeaderLine() async throws {
    let frames = await Self.frames()
    let first = try #require(try Self.agentButtons(in: frames).first)
    let role = try Self.agentRole(in: frames)
    let columnStart = role.minX - EditorStyle.default.spacing.s - EditorStyle.defaultSymbolColumnWidth

    #expect(abs(first.minX - columnStart) <= Self.tolerance, "first \(first) role \(role)")
  }

  /// A production change that fails this test: the buttons have the widths
  /// of their symbols, so the steps between them differ.
  @Test func eachTwoButtonsStandOneColumnStepApart() async throws {
    let frames = await Self.frames()
    let buttons = try Self.agentButtons(in: frames)

    for (left, right) in zip(buttons, buttons.dropFirst()) {
      #expect(abs(right.midX - left.midX - Self.columnStep) <= Self.tolerance, "left \(left) right \(right)")
    }
  }

  /// A production change that fails this test: the line of the buttons has
  /// the height of a toolbar button, so the space below the symbols of the
  /// buttons is larger than the bottom inset of the other cards.
  ///
  /// The line of the buttons has the height of the header line, and the two
  /// lines stand one spacing from the text. Thus the middle of a button is
  /// as far below the text as the middle of the header line is above it. An
  /// accessibility frame is in screen points with y up, so the bottom of a
  /// frame is its `minY`.
  @Test func theLineOfTheButtonsHasTheHeightOfAHeaderLine() async throws {
    let frames = await Self.frames()
    let first = try #require(try Self.agentButtons(in: frames).first)
    let role = try Self.agentRole(in: frames)
    let text = try #require(frames[ResponseView.textIdentifier], "\(frames.keys.sorted())")
    let below = text.minY - first.midY
    let above = role.midY - text.maxY

    #expect(abs(below - above) <= Self.tolerance, "first \(first) text \(text) role \(role)")
  }
}
