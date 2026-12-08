import AgentViewKitTestSupport
import AppKit
import Testing

@testable import AgentViewKit

/// The mouse moves that a test sends (``MouseMoves``) reach SwiftUI,
/// whatever the state of the cursor of the window server (card ^pjfzep0).
@MainActor @Suite struct MouseMovesTests {
  /// The number of mouse moves of the send.
  static let moves = 2

  /// A production change that fails this test: ``MouseMoves`` sends the
  /// moves with the cursor state of the window server, so a cursor that the
  /// front app hides while the user types makes SwiftUI drop each move, and
  /// SwiftUI hit-tests no hover responder.
  @Test func aMoveUnderAHiddenCursorHitTestsTheHoverResponder() throws {
    let probe = HoverResponderProbe()
    let host = StaticRowHost(TranscriptStaticRowTests.plainAnswer, width: TranscriptRowHitTestTests.width)
    host.messageFooter = probe.footer
    host.showAtRestAndSettle()

    try CursorOverride.withCursor(hidden: true) {
      try host.moveMouse(over: probe, moves: Self.moves)
    }

    #expect(probe.hitTests.value > 0)
  }
}
