import SwiftUI

extension View {
  /// Sets the accessibility hint of the view when there is one.
  ///
  /// The kit shows no tooltip (the user, 2026-12-10: "no help text in the
  /// UI"), so data that a pointer cannot show stays for VoiceOver as the
  /// hint of its element. A view with no hint keeps no empty hint.
  ///
  /// - Parameter hint: The hint, or `nil` for no hint.
  /// - Returns: The view with the hint.
  package func accessibilityHint(ifAny hint: String?) -> some View {
    modifier(OptionalAccessibilityHint(hint: hint))
  }
}

/// The accessibility hint of a view, when it has one.
private struct OptionalAccessibilityHint: ViewModifier {
  /// The hint, or `nil` for no hint.
  let hint: String?

  func body(content: Content) -> some View {
    if let hint {
      content.accessibilityHint(hint)
    } else {
      content
    }
  }
}
