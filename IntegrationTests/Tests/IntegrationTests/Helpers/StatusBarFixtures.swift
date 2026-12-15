import AgentViewKitStyle
import EditorSwiftUI

/// The sample parts of a ``StatusBar`` that more than one suite shows.
@MainActor
enum StatusBarFixtures {
  /// Makes a Reload button of a bar that takes a press.
  ///
  /// - Parameters:
  ///   - identifier: The accessibility identifier of the button.
  ///   - hint: The accessibility hint of the button, or `nil` for no hint.
  ///   - perform: The closure that a press calls. The default does nothing.
  /// - Returns: The action.
  static func reloadAction(
    identifier: String, hint: String? = nil, perform: @escaping @MainActor () -> Void = {}
  ) -> StatusBar.Action {
    StatusBar.Action(
      title: "Reload", systemImage: EditorSymbol.action(.reload).systemImage, identifier: identifier,
      isEnabled: true, hint: hint, perform: perform)
  }
}
