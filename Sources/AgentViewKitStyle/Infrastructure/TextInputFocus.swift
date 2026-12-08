import AppKit
import EditorCommands
import EditorCommandsUI

/// The one rule of the view kits that tells if a text input has the focus.
///
/// It is in the style library with `package` access, so that AgentViewKit and
/// the shared views of the style library, such as ``TrashList``, read one
/// rule. A host does not see it.
///
/// A text input that has the focus has an editable text view as the first
/// responder of its window: the field editor of an `NSTextField`, or the
/// input text view of an EditorKit editor or field. That text view must get
/// Return, Esc, the arrow keys and the typed characters, and Command-G stays
/// its find (D133, D137 (d)). A text view that does not edit, such as a
/// selectable label or a rendered message, is not a text input.
package enum TextInputFocus {
  /// Tells if `responder` is a text input that edits.
  ///
  /// - Parameter responder: The first responder of a window, or `nil`.
  /// - Returns: `true` when `responder` is an editable text view.
  package static func isEditing(_ responder: NSResponder?) -> Bool {
    guard let text = responder as? NSText else { return false }
    return text.isEditable
  }

  /// The reason of a command that is not available while a text input has
  /// the focus.
  package static var reason: String {
    String(localized: "The focus is in a text input.", bundle: .module)
  }

  /// The path of the scope of the text input that has the focus of `window`.
  ///
  /// - Parameters:
  ///   - window: The window, or `nil`.
  ///   - system: The command system whose geometry knows the scopes of
  ///     `window`, or `nil`.
  /// - Returns: The path of the innermost scope that holds the text input, or
  ///   `nil` when no text input of `window` has the focus or no scope holds
  ///   it.
  package static func editingPath(in window: NSWindow?, of system: CommandSystem?) -> FocusPath? {
    guard let window, let system, isEditing(window.firstResponder) else { return nil }
    return system.geometry.focusedPath(in: window)
  }

  /// The availability of a command with a key at `scope`, while the text
  /// input at `editingPath` has the focus.
  ///
  /// A key keeps its text meaning in a text field (decision of the user,
  /// 2026-12-07). Thus the command is not available while a text input in
  /// its scope has the focus, and the key goes on to the text input. A text
  /// input outside the scope does not stop the command, so its buttons and
  /// its context menu stay on.
  ///
  /// - Parameters:
  ///   - scope: The path of the scope of the command.
  ///   - editingPath: The path of the scope of the text input that has the
  ///     focus, or `nil`.
  /// - Returns: `.unavailable` when `scope` holds `editingPath`, else `nil`.
  package static func availability(in scope: FocusPath, editingPath: FocusPath?) -> Availability? {
    guard let editingPath, scope.isAncestor(of: editingPath) else { return nil }
    return .unavailable(reason: reason)
  }

  /// The availability of a command after the text input rule.
  ///
  /// The own rule of the command comes first, so its reason stays. When the
  /// command can run and has a key, the text input rule
  /// (``availability(in:editingPath:)``) comes next.
  ///
  /// - Parameters:
  ///   - availability: The availability of the own rule of the command.
  ///   - hasKey: Whether the command has a key.
  ///   - scope: The path of the scope that handles the command.
  ///   - editingPath: Gives the path of the scope of the text input that has
  ///     the focus, or `nil`.
  /// - Returns: `availability`, or `.unavailable` when a text input in
  ///   `scope` has the focus.
  package static func gate(
    _ availability: Availability, hasKey: Bool, in scope: FocusPath, editingPath: @MainActor () -> FocusPath?
  ) -> Availability {
    guard hasKey, availability.isAvailable else { return availability }
    return self.availability(in: scope, editingPath: editingPath()) ?? availability
  }

  /// Makes the seam that a target reads to learn the path of the text input
  /// that has the focus (``editingPath(in:of:)``).
  ///
  /// The seam holds `view` weakly, so a target does not keep the view of
  /// its mount.
  ///
  /// - Parameters:
  ///   - view: A view in the window of the scope, such as the anchor of the
  ///     mount.
  ///   - system: Gives the command system of the scope, or `nil`.
  /// - Returns: The seam.
  package static func editingPathReader(
    of view: NSView, system: @escaping @MainActor () -> CommandSystem?
  ) -> @MainActor () -> FocusPath? {
    { [weak view] in editingPath(in: view?.window, of: system()) }
  }
}
