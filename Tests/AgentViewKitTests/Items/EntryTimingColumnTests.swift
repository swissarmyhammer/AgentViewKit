// The frame checks of the time line of a row.
import AppKit
import EditorStyle
import EditorTestSupport
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The time line below a row of a conversation (`.transcriptTiming()`) has
/// the symbol column and the title x of the card of the row (the user,
/// 2026-12-06). A time line outside a row (`.entryTiming(_:)`) has no row
/// inset.
///
/// Each test lays out a view in a window that is never ordered in
/// (``ControlProbe``), and reads the frames of the elements.
@MainActor @Suite struct EntryTimingColumnTests {
  /// The most distance between two edges that the test counts as one, in
  /// points: a 1x screen snaps a frame to a whole point.
  static let tolerance: CGFloat = 1

  /// The size of the layout.
  static let size = CGSize(width: 420, height: 300)

  /// The accessibility identifier of the view that a time line stands below
  /// outside a row.
  static let hostIdentifier = "host-row-of-a-time-line"

  /// The distance from the leading edge of a header line to its title.
  static let columnStep = EditorStyle.defaultSymbolColumnWidth + EditorStyle.default.spacing.s

  /// The frames of the elements of a view, by accessibility identifier.
  static func frames(of view: some View) async -> [String: CGRect] {
    await ControlProbe.host(view, size: size) { hosting in
      var frames: [String: CGRect] = [:]
      for node in accessibilityNodes(of: hosting).flatMap({ accessibilitySubtree(of: $0) }) {
        if let id = accessibilityIdentifier(of: node), let frame = accessibilityFrame(of: node) {
          frames[id] = frame
        }
      }
      return frames
    }
  }

  /// The frame of the text of the one time line.
  static func timing(in frames: [String: CGRect]) throws -> CGRect {
    let matches = frames.filter { $0.key.hasPrefix(EntryTimingView.identifierPrefix) }
    try #require(matches.count == 1, "\(frames.keys.sorted())")
    return try #require(matches.first?.value)
  }

  /// A production change that fails this test: the time line of a row
  /// starts at the edge of the card, or has a smaller space after its
  /// symbol, so its text does not start at the title x of the card.
  @Test func theTimeOfARowStartsAtTheTitleXOfItsCard() async throws {
    let session = SessionModel.preview(transcript: [.user("Run the checkout tests.")])
    let frames = await Self.frames(of: ConversationView(session: session).transcriptTiming())
    let role = try #require(frames[MessageHeader.roleIdentifier], "\(frames.keys.sorted())")
    let timing = try Self.timing(in: frames)

    #expect(abs(timing.minX - role.minX) <= Self.tolerance, "timing \(timing) role \(role)")
  }

  /// A production change that fails this test: each time line has the inset
  /// of a row card, so a time line below a view of a host does not start at
  /// the leading edge of that view.
  @Test func aTimeOutsideARowHasNoRowInset() async throws {
    let session = SessionModel.preview(transcript: [.user("Run the checkout tests.")])
    let entry = try #require(session.transcript.first)
    let view = Text(verbatim: "A row of the host")
      .accessibilityIdentifier(Self.hostIdentifier)
      .entryTiming(entry)
    let frames = await Self.frames(of: view)
    let host = try #require(frames[Self.hostIdentifier], "\(frames.keys.sorted())")
    let timing = try Self.timing(in: frames)

    // The text stands one symbol column and one space after the leading
    // edge of the view above it.
    #expect(abs(timing.minX - (host.minX + Self.columnStep)) <= Self.tolerance, "timing \(timing) host \(host)")
  }
}
