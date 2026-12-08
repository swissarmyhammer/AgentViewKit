import AppKit
import ObjectiveC
import Synchronization

/// The hidden state of the cursor that SwiftUI reads for each hover event,
/// as a test sets it (card ^pjfzep0).
///
/// SwiftUI drops each hover event that does not end the hover, such as an
/// enter or a move, while `+[NSCursor _isHidden]` is `true`. That method
/// reads the cursor of the window server, not the cursor of the process.
/// The front app hides that cursor while the user types, and the cursor
/// stays hidden until the real mouse moves. Thus a state outside the test
/// process decides if a sent move reaches SwiftUI, and a test cannot hide
/// the cursor with a public method of a process that is not active.
///
/// The override replaces the method one time in the process. In the body
/// of ``withCursor(hidden:perform:)``, the method gives the state of the
/// test. Out of each body, the method gives the state of the window server.
///
/// The unit tests (`MouseMoves`) and the hosted tests send their mouse moves
/// in a body of the override, so the override is in the shared test support.
@MainActor public enum CursorOverride {
  /// The selector of the class method of `NSCursor` that SwiftUI reads.
  public static let selectorName = "_isHidden"

  /// The state that the test sets, or `nil` out of each body.
  private static let state = Mutex<Bool?>(nil)

  /// The result of the one replacement of the method in the process.
  private static let installation = Result { try install() }

  /// Runs `body` with the cursor hidden when `hidden` is `true`, and
  /// visible when it is `false`, as SwiftUI reads it. After the body, the
  /// state of the outer body comes back, or the state of the window
  /// server.
  ///
  /// - Parameters:
  ///   - hidden: The hidden state of the cursor in the body.
  ///   - body: The work that sends the events.
  /// - Returns: The value of `body`.
  /// - Throws: ``CursorOverrideError/noHiddenMethod`` when `NSCursor` has
  ///   no such method, or the error of `body`.
  public static func withCursor<Value>(hidden: Bool, perform body: () throws -> Value) throws -> Value {
    try installation.get()
    let outer = state.withLock { current in
      defer { current = hidden }
      return current
    }
    defer { state.withLock { $0 = outer } }
    return try body()
  }

  /// Replaces the class method with a block that gives the state of the
  /// test when a body runs, and calls the old method when no body runs.
  ///
  /// - Throws: ``CursorOverrideError/noHiddenMethod`` when `NSCursor` has
  ///   no such method.
  private static func install() throws {
    let selector = NSSelectorFromString(selectorName)
    guard let method = class_getClassMethod(NSCursor.self, selector) else {
      throw CursorOverrideError.noHiddenMethod
    }
    typealias Implementation = @convention(c) (AnyObject, Selector) -> Bool
    let old = unsafeBitCast(method_getImplementation(method), to: Implementation.self)
    let block: @convention(block) (AnyObject) -> Bool = { cursorClass in
      state.withLock { $0 } ?? old(cursorClass, selector)
    }
    method_setImplementation(method, imp_implementationWithBlock(block))
  }
}

/// The failure of a ``CursorOverride``.
public enum CursorOverrideError: Error {
  /// `NSCursor` has no class method of the name
  /// ``CursorOverride/selectorName``.
  case noHiddenMethod
}
