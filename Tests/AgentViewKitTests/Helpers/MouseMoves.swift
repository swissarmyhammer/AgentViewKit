import AgentViewKitTestSupport
import AppKit

/// The mouse moves that a test sends to the host of a window that is never
/// ordered in (card ^9ync5h3, card ^y4ym5m4).
///
/// AppKit sends no mouse event of its own to a window that is never
/// ordered in. The host first takes `mouseEntered(with:)`, as its tracking
/// area gives it when the mouse comes in: with no enter, SwiftUI hit-tests
/// no hover responder for a move. Then the host takes one
/// `mouseMoved(with:)` for each other point, and the blocks of the main run
/// loop that each move added run (``PendingRunLoopBlocks``). Last, the host
/// takes `mouseExited(with:)` at the last point, as its tracking area gives
/// it when the mouse leaves. SwiftUI keeps the state of the hover for the
/// process: a window that the mouse entered and never left, and that a test
/// then closes, makes SwiftUI drop the moves of the windows of later tests.
///
/// SwiftUI also drops the enter and each move while the cursor of the
/// window server is hidden, as it is while the user types in the front app
/// (card ^pjfzep0). Thus the events go to the host with a visible cursor
/// (``CursorOverride``).
@MainActor enum MouseMoves {
  /// Sends the mouse into `host` at the first point, and then to each other
  /// point in order, with a visible cursor.
  ///
  /// Two points at the same place are no move of the mouse: SwiftUI tells
  /// a row under a still mouse that the mouse is on it in the same way when
  /// the content moves under the mouse or comes to rest under it.
  ///
  /// - Parameters:
  ///   - points: The places of the mouse, in the coordinates of the window.
  ///   - host: The host view of the window.
  ///   - window: The window.
  /// - Throws: ``MouseMovesError/noMouseEvent`` when AppKit gives no event,
  ///   or ``CursorOverrideError/noHiddenMethod`` when the cursor state
  ///   cannot be set.
  static func send(_ points: [CGPoint], to host: NSView, in window: NSWindow) throws {
    try CursorOverride.withCursor(hidden: false) {
      try sendEvents(points, to: host, in: window)
    }
  }

  /// Sends the enter, each move and the exit to `host`
  /// (``send(_:to:in:)``).
  ///
  /// - Parameters:
  ///   - points: The places of the mouse, in the coordinates of the window.
  ///   - host: The host view of the window.
  ///   - window: The window.
  /// - Throws: ``MouseMovesError/noMouseEvent`` when AppKit gives no event.
  private static func sendEvents(_ points: [CGPoint], to host: NSView, in window: NSWindow) throws {
    guard let first = points.first else { return }
    host.mouseEntered(with: try event(at: first, number: .zero, in: window))
    for (number, point) in points.enumerated().dropFirst() {
      host.mouseMoved(with: try event(at: point, number: number, in: window))
      PendingRunLoopBlocks.run()
    }
    host.mouseExited(with: try event(at: points[points.count - 1], number: points.count, in: window))
    PendingRunLoopBlocks.run()
  }

  /// A mouse move of a window.
  ///
  /// - Parameters:
  ///   - point: The place of the mouse, in the coordinates of the window.
  ///   - number: The number of the event.
  ///   - window: The window.
  /// - Returns: The event.
  private static func event(at point: CGPoint, number: Int, in window: NSWindow) throws -> NSEvent {
    let event = NSEvent.mouseEvent(
      with: .mouseMoved, location: point, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
      context: nil, eventNumber: number, clickCount: 0, pressure: 0)
    guard let event else { throw MouseMovesError.noMouseEvent }
    return event
  }
}

/// The failure of a ``MouseMoves`` send.
enum MouseMovesError: Error {
  /// AppKit gave no mouse event.
  case noMouseEvent
}
