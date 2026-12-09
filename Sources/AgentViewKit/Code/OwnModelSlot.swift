import EditorCore
import EditorSwiftUI

/// The model that a view keeps in its state when the host gives no model.
///
/// ``CodeBlockView``, ``CommandOutputView``, and ``TerminalView`` keep a
/// read-only slot in a `@State` value. The text inputs of the kit, such as
/// the comment field of ``PermissionView``, the search field of
/// ``SessionListView``, and ``ElicitationTextField``, keep an editable slot.
/// The slot makes the model at the first read. A `@State` value that holds
/// the model directly would make a new model each time SwiftUI makes the
/// view value again.
final class OwnModelSlot {
  /// Whether the model of the slot takes edits.
  private let isEditable: Bool

  /// The model, or `nil` before the first read.
  private var model: EditorModel?

  /// Makes an empty slot.
  ///
  /// - Parameter editable: Whether the model of the slot takes edits. The
  ///   default makes a read-only model.
  init(editable: Bool = false) {
    isEditable = editable
  }

  /// The model of the slot. The first read makes the model with `make`.
  ///
  /// - Parameters:
  ///   - text: The text of a new model.
  ///   - make: Makes a model that holds a text, such as a read-only model in
  ///     the rendered presentation (``RenderedMarkdownView``).
  /// - Returns: The model.
  func model(text: String, make: (String) -> EditorModel) -> EditorModel {
    if let model {
      return model
    }
    let model = make(text)
    self.model = model
    return model
  }

  /// The editable model of the slot, with `secrecy`. The first read makes a
  /// model that holds `text`. A later read makes a new model when the model
  /// of the slot has another secrecy, for example when SwiftUI keeps the
  /// state of a view for the field of another request, so a model never
  /// holds an answer with a weaker secrecy than the answer needs.
  ///
  /// - Parameters:
  ///   - text: The text of a new model.
  ///   - secrecy: The secrecy of the model (EditorKit's `EditorSecrecy`).
  /// - Returns: The model.
  func model(text: String, secrecy: EditorSecrecy) -> EditorModel {
    if let model, model.secrecy == secrecy {
      return model
    }
    let model = EditorModel(text, secrecy: secrecy)
    self.model = model
    return model
  }

  /// The model of the slot. The first read makes a model that holds `text`:
  /// an editable model when the slot is editable, and a read-only model
  /// otherwise.
  ///
  /// - Parameter text: The text of a new model.
  /// - Returns: The model.
  func model(text: String) -> EditorModel {
    model(text: text) { isEditable ? EditorModel($0) : EditorModel.makeReadOnly($0) }
  }
}
