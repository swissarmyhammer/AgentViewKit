import Foundation
import FoundationModelsACP
import Testing

@testable import AgentViewKit

/// Checks the decode of the usage of a turn from the `_meta` of an agent
/// message, and the values that the Generation group shows from it.
@Suite struct TurnUsageTests {
  /// The `_meta` of a message with the usage object `usage`.
  ///
  /// - Parameter usage: The JSON text of the usage object.
  /// - Returns: The `_meta` value.
  private static func meta(_ usage: String) throws -> JSONValue {
    try JSONDecoder().decode(JSONValue.self, from: Data(#"{"sah/turnUsage": \#(usage)}"#.utf8))
  }

  @Test func aMetaWithNoUsageHasNoUsage() throws {
    let meta = try JSONDecoder().decode(JSONValue.self, from: Data(#"{"sah": {}}"#.utf8))

    #expect(TurnUsage.extract(from: meta) == nil)
  }

  @Test func noMetaHasNoUsage() {
    #expect(TurnUsage.extract(from: nil) == nil)
  }

  @Test func theUsageReadsEachField() throws {
    let usage = try #require(
      TurnUsage.extract(
        from: try Self.meta(
          #"""
          {"model": "m1", "slot": "standard", "effort": "xhigh", "inputTokens": 1834, "cachedTokens": 1200,
           "outputTokens": 412, "firstTokenMs": 640, "decodeMs": 9120, "durationMs": 10380}
          """#)))

    #expect(
      usage
        == TurnUsage(
          model: "m1", slot: "standard", effort: "xhigh", inputTokens: 1834, cachedTokens: 1200, outputTokens: 412,
          firstTokenMs: 640, decodeMs: 9120, durationMs: 10380))
  }

  @Test func aFieldThatIsAbsentIsNil() throws {
    let usage = try #require(TurnUsage.extract(from: try Self.meta(#"{"model": "m1"}"#)))

    #expect(usage == TurnUsage(model: "m1"))
  }

  @Test func theTokensPerSecondAreTheOutputTokensOverTheDecodeSeconds() {
    #expect(TurnUsage(outputTokens: 500, decodeMs: 10_000).tokensPerSecond == 50)
  }

  @Test func theTokensPerSecondAreRoundedToTenths() {
    #expect(TurnUsage(outputTokens: 412, decodeMs: 9120).tokensPerSecond == 45.2)
  }

  @Test func aDecodeTimeOfZeroGivesNoTokensPerSecond() {
    #expect(TurnUsage(outputTokens: 500, decodeMs: 0).tokensPerSecond == nil)
  }

  @Test func noDecodeTimeGivesNoTokensPerSecond() {
    #expect(TurnUsage(outputTokens: 500).tokensPerSecond == nil)
  }

  @Test func noOutputTokensGiveNoTokensPerSecond() {
    #expect(TurnUsage(decodeMs: 10_000).tokensPerSecond == nil)
  }

  @Test func theFirstTokenIsADurationInMilliseconds() {
    #expect(TurnUsage(firstTokenMs: 640).firstToken == .milliseconds(640))
  }

  @Test func theDurationIsADurationInMilliseconds() {
    #expect(TurnUsage(durationMs: 10_380).duration == .milliseconds(10_380))
  }
}
