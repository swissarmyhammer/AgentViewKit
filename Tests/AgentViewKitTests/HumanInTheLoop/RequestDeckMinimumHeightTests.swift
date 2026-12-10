@testable import AgentViewKit
import AgentViewKitTestSupport
import EditorTestSupport
import Foundation
import Testing

/// The minimum height of a ``RequestDeck``, which a host such as the composer
/// slot of a thread view gives to the window.
///
/// The minimum probe of a host proposes a zero size. At a zero width, each
/// button of a card that has an icon shows its icon alone, in a square that
/// is as high as the longer side of its symbol. A wide symbol, such as the
/// symbol of Reject with Comment…, makes that square higher than the button
/// with its caption. The minimum height of the deck must not be more than
/// its height at the width of the window all the same.
@MainActor struct RequestDeckMinimumHeightTests {
  /// The width of the window of the test, in points.
  static let windowWidth: CGFloat = 640

  /// The JSON-RPC id of the first permission request of the test.
  static let firstRequestID = 100

  /// A production change that fails this test: the stack of the deck gives
  /// each card its height at a zero size as its minimum height, so a squeezed
  /// button row with a wide symbol makes the deck higher than at the width of
  /// the window.
  @Test func theMinimumHeightOfADeckIsNotMoreThanItsHeightAtTheWindowWidth() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    try await session.sendInOrder([.permission(id: Self.firstRequestID), .permission(id: Self.firstRequestID + 1)])

    HostedLayoutExpectations.expectMinimumHeightFitsWidth(
      of: RequestDeck(session: session.model), width: Self.windowWidth)
  }
}
