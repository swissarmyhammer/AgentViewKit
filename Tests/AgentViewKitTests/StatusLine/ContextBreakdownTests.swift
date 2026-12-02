import FoundationModelsACP
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// The breakdown of the context window that the agent sends in the
/// `_meta.sah.contextBreakdown` key of a `usage` update (Testudo D228).
@Suite struct ContextBreakdownTests {
  /// A `usage` update whose metadata has the breakdown `parts`, in wire
  /// order.
  ///
  /// - Parameter parts: The name and the tokens of each part.
  /// - Returns: The update.
  static func usage(_ parts: [(String, Int)]) -> UsageUpdate {
    let entries = parts.map { JSONValue.object(["part": .string($0.0), "tokens": .number(Double($0.1))]) }
    return UsageUpdate(
      size: 200_000, used: parts.map(\.1).reduce(0, +),
      meta: .object(["sah": .object(["contextBreakdown": .array(entries)])]))
  }

  /// The parts of a breakdown in wire order: Other first, then an unknown
  /// part, then known parts out of the known order.
  static let wireParts: [(String, Int)] = [
    ("other", -120), ("cacheHints", 300), ("messages", 9_000), ("systemPrompt", 4_000),
  ]

  /// A production change that fails this test: the breakdown reads a key
  /// that is not nested in `sah`, or it gives a value with no key.
  @Test func theBreakdownReadsTheNestedKeyAndIsNilWithNoKey() {
    #expect(ContextBreakdown(usage: Self.usage([("messages", 10)])) != nil)
    #expect(ContextBreakdown(usage: UsageUpdate(size: 10, used: 1)) == nil)
    #expect(
      ContextBreakdown(
        usage: UsageUpdate(size: 10, used: 1, meta: .object(["contextBreakdown": .array([])]))) == nil)
  }

  /// A production change that fails this test: the parts are in wire
  /// order, or an unknown part comes after Other.
  @Test func thePartsAreInTheKnownOrderWithUnknownPartsBeforeOther() throws {
    let breakdown = try #require(ContextBreakdown(usage: Self.usage(Self.wireParts)))

    #expect(breakdown.parts.map(\.name) == ["systemPrompt", "messages", "cacheHints", "other"])
    #expect(breakdown.parts.map(\.tokens) == [4_000, 9_000, 300, -120])
  }

  /// A production change that fails this test: a known part has no label
  /// of its own, or an unknown part does not show its raw name.
  @Test func eachPartHasItsLabelAndAnUnknownPartHasItsRawName() {
    #expect(
      ContextBreakdown.knownPartNames.map(ContextBreakdown.label(forPart:)) == [
        "System Prompt", "Tool Definitions", "Agent and Skill Instructions", "Messages", "Tool Calls",
        "Tool Output", "Files and Attachments", "Other",
      ])
    #expect(ContextBreakdown.label(forPart: "cacheHints") == "cacheHints")
  }

  /// A production change that fails this test: the tokens of a part are
  /// not found by its name, or a missing part gives a value.
  @Test func theTokensOfAPartAreFoundByName() throws {
    let breakdown = try #require(ContextBreakdown(usage: Self.usage(Self.wireParts)))

    #expect(breakdown.tokens(ofPart: "messages") == 9_000)
    #expect(breakdown.tokens(ofPart: "toolOutput") == nil)
  }

  /// A production change that fails this test: the unknown parts are not
  /// in wire order, or they hold a known part.
  @Test func theUnknownPartsAreInWireOrder() throws {
    let breakdown = try #require(
      ContextBreakdown(usage: Self.usage([("zeta", 1), ("messages", 2), ("alpha", 3)])))

    #expect(breakdown.unknownParts.map(\.name) == ["zeta", "alpha"])
  }
}
