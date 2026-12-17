import EditorInspector
import Foundation
import FoundationModelsACP

/// The Generation group of the inspector of an agent message: the model,
/// the effort, the tokens and the times of the turn that the agent puts in
/// the `_meta` of the last message of the turn (``TurnUsage``).
///
/// Each row shows only while the usage has its value, so a message with no
/// usage shows no row, and EditorKit then shows no Generation group.
enum GenerationInspection {
  /// The format of the time to the first token: the narrow units down to
  /// the millisecond, such as "640ms" or "1s 200ms".
  static let firstTokenStyle = Duration.UnitsFormatStyle(
    allowedUnits: [.minutes, .seconds, .milliseconds], width: .narrow, zeroValueUnits: .hide)

  /// The text of a count of tokens of the turn: the ``TokenCountText`` of
  /// the count.
  ///
  /// - Parameter count: The count, or `nil` when the agent gave none.
  /// - Returns: The text, such as `2K`, or `nil` for no count.
  static func tokenText(_ count: Int?) -> String? {
    count.map { TokenCountText.text($0) }
  }

  /// The Generation group of a model whose `_meta` holds the usage of a
  /// turn.
  ///
  /// - Parameter meta: The `_meta` of one model, or `nil`.
  /// - Returns: The group.
  static func group<Model: InspectableClientModel>(
    _ meta: @escaping @MainActor (Model) -> JSONValue?
  ) -> FieldGroup<InspectedClientModel<Model>> {
    let usage: @MainActor (InspectedClientModel<Model>) -> TurnUsage? = { TurnUsage.extract(from: meta($0.model)) }
    return FieldGroup(FieldLabel(localized: "Generation", bundle: .module)) {
      InspectionField.present(FieldLabel(localized: "Model", bundle: .module)) { usage($0)?.model }
      InspectionField.present(FieldLabel(localized: "Slot", bundle: .module)) { usage($0)?.slot }
      InspectionField.present(FieldLabel(localized: "Effort", bundle: .module)) { usage($0)?.effort }
      InspectionField.present(FieldLabel(localized: "Tokens In", bundle: .module)) { tokenText(usage($0)?.inputTokens) }
      InspectionField.present(FieldLabel(localized: "Cached Tokens", bundle: .module)) { tokenText(usage($0)?.cachedTokens) }
      InspectionField.present(FieldLabel(localized: "Tokens Out", bundle: .module)) { tokenText(usage($0)?.outputTokens) }
      DisplayField(FieldLabel(localized: "First Token", bundle: .module), format: firstTokenStyle) {
        usage($0)?.firstToken
      }
      .visible { usage($0)?.firstToken != nil }
      DisplayField(InspectionLabel.duration, format: EntryTimingView.lineDurationStyle) { usage($0)?.duration }
        .visible { usage($0)?.duration != nil }
      InspectionField.present(FieldLabel(localized: "Tokens/s", bundle: .module)) { usage($0)?.tokensPerSecond }
    }
  }
}
