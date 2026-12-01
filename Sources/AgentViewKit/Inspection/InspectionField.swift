import EditorInspector
import EditorSwiftUI

/// The read-only rows of the inspectors of the client models that show only
/// while the model has their value.
///
/// An inspector shows short facts: a row whose value is absent does not
/// show, so the inspector shows no dash for a fact that the agent did not
/// give. Each function gives the EditorKit field kind of its value type, so
/// a count shows in the integer format of the locale and a preview shows in
/// a `PreviewField`. While the value is absent, the get block gives a
/// stand-in value that no row shows.
enum InspectionField {
  /// A text row that shows only while the model has its text.
  ///
  /// - Parameters:
  ///   - label: The label of the row.
  ///   - value: The text of one object, or `nil` when it has none.
  /// - Returns: The read-only text field.
  static func present<Object: AnyObject>(
    _ label: FieldLabel, _ value: @escaping @MainActor (Object) -> String?
  ) -> Field<Object, String> {
    present(label, placeholder: "", value) { Field($0, $1) }
  }

  /// A count row that shows only while the model has its count.
  ///
  /// - Parameters:
  ///   - label: The label of the row.
  ///   - value: The count of one object, or `nil` when it has none.
  /// - Returns: The read-only number field, in the integer format.
  static func present<Object: AnyObject>(
    _ label: FieldLabel, _ value: @escaping @MainActor (Object) -> Int?
  ) -> Field<Object, Int> {
    present(label, placeholder: .zero, value) { Field($0, $1) }
  }

  /// A number row that shows only while the model has its number.
  ///
  /// - Parameters:
  ///   - label: The label of the row.
  ///   - value: The number of one object, or `nil` when it has none.
  /// - Returns: The read-only number field, in the number format.
  static func present<Object: AnyObject>(
    _ label: FieldLabel, _ value: @escaping @MainActor (Object) -> Double?
  ) -> Field<Object, Double> {
    present(label, placeholder: .zero, value) { Field($0, $1) }
  }

  /// A preview row that shows only while the model has its preview.
  ///
  /// - Parameters:
  ///   - label: The label of the row.
  ///   - value: The preview of one object, or `nil` when it has none.
  /// - Returns: The read-only preview field.
  static func present<Object: AnyObject>(
    _ label: FieldLabel, _ value: @escaping @MainActor (Object) -> PreviewValue?
  ) -> Field<Object, PreviewValue> {
    present(label, placeholder: InspectionPreview.none, value) { Field($0, $1) }
  }

  /// A row of any value type that shows only while the model has its value:
  /// the one body of the typed rows above.
  ///
  /// The field kind of a value type comes from the `Field` initializer of
  /// that type, so each typed row gives its initializer as `field`.
  ///
  /// - Parameters:
  ///   - label: The label of the row.
  ///   - placeholder: The stand-in value of the get block while the object
  ///     has no value. No row shows it.
  ///   - value: The value of one object, or `nil` when it has none.
  ///   - field: The `Field` initializer of the value type, which takes the
  ///     label and the get block.
  /// - Returns: The read-only field, visible only while the value is present.
  private static func present<Object: AnyObject, Value>(
    _ label: FieldLabel, placeholder: Value, _ value: @escaping @MainActor (Object) -> Value?,
    field: (FieldLabel, @escaping @MainActor (Object) -> Value) -> Field<Object, Value>
  ) -> Field<Object, Value> {
    field(label) { value($0) ?? placeholder }
      .visible { value($0) != nil }
  }

  /// The preview of an identifier, such as the ACP id of an entry: its text
  /// as monospaced code with no grammar.
  ///
  /// EditorKit's inspector has no smaller or secondary text style for a
  /// row. Monospaced code is the EditorKit kind that shows an id as a
  /// technical detail, and not as a main fact. The read-only editor of the
  /// preview lets the user select and copy the id.
  ///
  /// - Parameter id: The identifier.
  /// - Returns: The code preview of the identifier.
  static func identifierPreview(of id: String) -> PreviewValue {
    .code(id, language: nil)
  }
}
