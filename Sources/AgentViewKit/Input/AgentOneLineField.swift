import EditorCore
import EditorStyle
import EditorSwiftUI
import SwiftUI

/// A one-line text input of the kit: the EditorKit one-line field
/// (`SingleLineField`) in the edge of a kit text input.
///
/// The field edits in place (EditorKit `EditSession.swift`). Return and
/// Command-Return insert no line. They run the default action of the
/// enclosing scope when that scope binds it with `takesReturnInFields`
/// (EditorKit), such as Reject with Comment of a permission card or Go to
/// Session of the jump list. With no such default action, they commit the
/// edit. Esc is Cancel Edit (`edit.cancel`) of the keymap: it puts back the
/// text that the field had when it got the focus, and then runs the
/// `nav.drillOut` of the host. A focus loss commits the edit and keeps the
/// text. An undo or a redo of a cancel writes the text into the model of
/// the field. A paste puts its lines on one line.
///
/// A commit only keeps the text in the model of the field. The field runs
/// no action of its own: each action that a key in the field runs is a
/// command of the keymap.
///
/// The field has its own `editor:` command scope, whose id is the
/// accessibility identifier. A focus that lands on a scope around the field
/// stays on that scope, and a focus that lands on the scope of the field
/// goes into the field.
///
/// The text view of the field carries the accessibility identifier, so a
/// test finds one element to type into, and the placeholder as its
/// accessibility label. While the field is empty, EditorKit gives the text
/// view the placeholder as its accessibility hint too.
struct AgentOneLineField: View {
  /// The model of the text of the field.
  let model: EditorModel

  /// The accessibility identifier of the text view, and the id of the
  /// `editor:` scope of the field.
  let identifier: String

  /// The text that the empty field shows, the accessibility label of the
  /// text view of the field, and its accessibility hint while it is empty.
  let placeholder: String

  /// The field, with the slots of a one-line input of the kit
  /// (``EditorSlotComposing/agentOneLineInput(identifier:placeholder:)``),
  /// in the edge of a kit text input.
  var body: some View {
    SingleLineField(model: model, id: identifier)
      .agentOneLineInput(identifier: identifier, placeholder: placeholder)
      .agentTextInputEdge()
  }
}

extension EditorSlotComposing {
  /// This EditorKit one-line field (a `SingleLineField`, a `NumberField` or
  /// a `DateField`) with the slots of a one-line input of the kit: it sizes
  /// to its content, shows `placeholder` while it is empty, and its text view
  /// carries `identifier` and `placeholder` as its label.
  ///
  /// The slots set no commit action, so a commit only keeps the edit. Return
  /// and Command-Return run the default action of the enclosing scope when
  /// that scope binds it with `takesReturnInFields` (EditorKit), such as
  /// Send Answer of an elicitation card.
  ///
  /// - Parameters:
  ///   - identifier: The accessibility identifier of the text view.
  ///   - placeholder: The text that the empty field shows, and the
  ///     accessibility label of the text view.
  /// - Returns: The same field, with the slots set.
  func agentOneLineInput(identifier: String, placeholder: String) -> Self {
    editorSizingMode(.intrinsic)
      .editorPlaceholder(placeholder)
      .editorTextAccessibilityIdentifier(identifier)
      .editorTextAccessibilityLabel(placeholder)
  }
}

extension View {
  /// Puts this text input in the edge of a kit text input: an inset from
  /// the edge, and the content edge with the small corners of
  /// `\.editorStyle`.
  ///
  /// - Returns: The input in its edge.
  func agentTextInputEdge() -> some View {
    modifier(AgentTextInputEdge())
  }
}

/// The edge of a kit text input: an inset of the text from the edge, and
/// `.inlineEdge(radius:)` with the small radius of the scale.
///
/// An EditorKit text input is bare (EditorKit `style.md`, rule 10): its
/// first glyph stands at its leading edge, with no text inset of its own
/// (EditorKit ^zycpt0j). So the edge gives the space around the input: the
/// control spacing of EditorKit (`.editorControlSpacing(_:)`) at the sides,
/// and the extra-small spacing of `\.editorStyle` above and below the line.
struct AgentTextInputEdge: ViewModifier {
  @Environment(\.editorStyle) private var editorStyle

  func body(content: Content) -> some View {
    content
      .editorControlSpacing(.horizontal)
      .padding(.vertical, editorStyle.spacing.xs)
      .inlineEdge(radius: editorStyle.radii.s)
  }
}

#Preview("One-line field") {
  AgentOneLineField(model: EditorModel(""), identifier: "preview-field", placeholder: "Search")
    .padding()
}
