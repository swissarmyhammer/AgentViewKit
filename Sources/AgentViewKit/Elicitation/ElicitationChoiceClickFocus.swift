import AppKit
import SwiftUI

/// The first responder of a window at the start of a click, held weakly.
@MainActor
private final class ClickStartResponder {
  /// The first responder when the click began, or `nil` before a click or
  /// once the responder is gone.
  weak var responder: NSResponder?

  /// Whether a click is under way.
  var isClicking = false
}

/// A click on a radio button selects its option and leaves the keyboard
/// focus where it was (macOS: a click on a radio button does not move the
/// focus to the control). The card around the group is focusable, so SwiftUI
/// would give the card the focus on the click, and the person would lose the
/// text field that they were typing in.
///
/// The modifier remembers the first responder of the window when the click
/// begins and gives it back when the click ends, in the same turn and once
/// more in the next turn of the run loop, as SwiftUI can move the focus after
/// the gesture ends.
private struct KeepsFocusOnClick: ViewModifier {
  /// The first responder at the start of the click.
  @State private var start = ClickStartResponder()

  func body(content: Content) -> some View {
    content.simultaneousGesture(
      DragGesture(minimumDistance: 0)
        .onChanged { _ in remember() }
        .onEnded { _ in restore() })
  }

  /// Remembers the first responder at the first change of a click.
  private func remember() {
    guard !start.isClicking else { return }
    start.isClicking = true
    start.responder = Self.window?.firstResponder
  }

  /// Gives the remembered first responder back, now and in the next turn.
  private func restore() {
    start.isClicking = false
    guard let responder = start.responder, let window = Self.window else { return }
    Self.giveBack(responder, in: window)
    Task { @MainActor [weak window, weak responder] in
      guard let responder, let window else { return }
      Self.giveBack(responder, in: window)
    }
  }

  /// The window of the current mouse event, or the key window.
  private static var window: NSWindow? {
    NSApp.currentEvent?.window ?? NSApp.keyWindow
  }

  /// Makes `responder` the first responder of `window` when another view
  /// took the focus.
  private static func giveBack(_ responder: NSResponder, in window: NSWindow) {
    guard window.firstResponder !== responder else { return }
    window.makeFirstResponder(responder)
  }
}

extension View {
  /// Keeps the keyboard focus where it was across a click on this view
  /// (``KeepsFocusOnClick``).
  ///
  /// - Returns: The view, whose click leaves the first responder alone.
  func keepsFocusOnClick() -> some View {
    modifier(KeepsFocusOnClick())
  }
}
