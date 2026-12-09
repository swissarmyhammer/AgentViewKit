import FoundationModelsACP
import FoundationModelsACPClient

nonisolated extension PendingElicitation {
  /// The `_meta` key of a sensitive request.
  static let sensitiveMetaKey = "sensitive"

  /// `true` when the agent marks the request as sensitive with
  /// `"sensitive": true` in its `_meta`, for example when it asks for the
  /// secret of an MCP server (FoundationModelsACPAgent D101).
  ///
  /// The form of a sensitive request shows each text answer in a secret
  /// field: EditorKit's secret model shows a bullet for each character, and
  /// no undo entry, cancel entry, log or copy holds the answer. The form keeps
  /// the answer in no state after the send
  /// (``ElicitationFieldContext/isSensitive``).
  public var isSensitive: Bool {
    guard case .object(let meta) = request.meta else { return false }
    return meta[Self.sensitiveMetaKey] == .bool(true)
  }
}
