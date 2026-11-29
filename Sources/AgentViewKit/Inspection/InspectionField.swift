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
    Field(label) { value($0) ?? "" }
      .visible { value($0) != nil }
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
    Field(label) { value($0) ?? .zero }
      .visible { value($0) != nil }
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
    Field(label) { value($0) ?? .zero }
      .visible { value($0) != nil }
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
    Field(label) { value($0) ?? InspectionPreview.none }
      .visible { value($0) != nil }
  }
}
