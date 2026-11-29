import Foundation
import FoundationModelsACP

/// The usage of one turn of the agent, as the agent puts it in the `_meta`
/// of the last message of the turn, under the ``metaKey`` member:
///
/// ```json
/// "_meta": {"sah/turnUsage": {"model": "mlx-community/Qwen3.8-27B-8bit", "slot": "standard",
///   "effort": "xhigh", "inputTokens": 1834, "cachedTokens": 1200, "outputTokens": 412,
///   "firstTokenMs": 640, "decodeMs": 9120, "durationMs": 10380}}
/// ```
///
/// The counts are integers and the times are milliseconds. The agent omits
/// each field that it does not know, so each field is optional. This type is
/// the one place that knows the keys: the Generation group of the inspector
/// of an agent message reads only its properties.
nonisolated struct TurnUsage: Decodable, Equatable, Sendable {
  /// The `_meta` member name of the usage object.
  static let metaKey = "sah/turnUsage"

  /// The number of milliseconds in one second.
  private static let millisecondsPerSecond = 1000.0

  /// The name of the model that made the turn.
  var model: String?

  /// The slot of the model, such as `standard`.
  var slot: String?

  /// The reasoning effort of the turn, such as `xhigh`.
  var effort: String?

  /// The number of the input tokens.
  var inputTokens: Int?

  /// The number of the input tokens that came from the cache.
  var cachedTokens: Int?

  /// The number of the output tokens.
  var outputTokens: Int?

  /// The time to the first output token, in milliseconds.
  var firstTokenMs: Int?

  /// The time of the decode of the output, in milliseconds.
  var decodeMs: Int?

  /// The time of the whole turn, in milliseconds.
  var durationMs: Int?

  /// Reads the usage from the `_meta` of a message.
  ///
  /// - Parameter meta: The `_meta` value, or `nil`.
  /// - Returns: The usage, or `nil` when `_meta` has no ``metaKey`` member,
  ///   or a member that is not a valid usage object.
  static func extract(from meta: JSONValue?) -> TurnUsage? {
    ExtensionMeta.payload(TurnUsage.self, in: meta, member: metaKey)
  }

  /// The steps of the rounded tokens per second: tenths.
  private static let tokensPerSecondSteps = 10.0

  /// The output tokens for each second of the decode, rounded to tenths,
  /// such as `45.2`, or `nil` when the usage has no output tokens, no decode
  /// time, or a decode time of zero.
  var tokensPerSecond: Double? {
    guard let outputTokens, let decodeMs, decodeMs > 0 else { return nil }
    let exact = Double(outputTokens) / (Double(decodeMs) / Self.millisecondsPerSecond)
    return (exact * Self.tokensPerSecondSteps).rounded() / Self.tokensPerSecondSteps
  }

  /// The time to the first output token, or `nil` when the usage does not
  /// have it.
  var firstToken: Duration? { firstTokenMs.map { .milliseconds($0) } }

  /// The time of the whole turn, or `nil` when the usage does not have it.
  var duration: Duration? { durationMs.map { .milliseconds($0) } }
}
