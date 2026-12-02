import EditorTheme
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// The data of the context use popover of the status bar: its title, the
/// sectors of its donut and the lines of its legend (Testudo D228).
@Suite struct ContextUsageChartTests {
  /// The locale of the number format of the texts.
  static let locale = Locale(identifier: "en_US")

  /// A use of 45% of a window of 200,000 tokens, with a breakdown whose
  /// `other` part is less than zero.
  static let usage = ContextBreakdownTests.usage([
    ("messages", 50_000), ("systemPrompt", 10_000), ("toolOutput", 30_000), ("cacheHints", 500),
    ("other", -500),
  ])

  /// The chart of ``usage``.
  static var chart: ContextUsageChart {
    ContextUsageChart(usage: usage)
  }

  /// A production change that fails this test: the title does not give the
  /// used tokens, the size and the percentage in the number format of the
  /// locale.
  @Test func theTitleGivesTheUsedTokensTheSizeAndThePercentage() {
    #expect(Self.chart.title(locale: Self.locale) == "90,000 of 200,000 tokens (45%)")
  }

  /// A production change that fails this test: the sectors are not the
  /// parts with tokens, largest first, then the free space, or a part has
  /// no fixed color of its own.
  @Test func theSectorsAreThePartsLargestFirstThenTheFreeSpace() {
    let sectors = Self.chart.sectors

    #expect(sectors.map(\.name) == ["messages", "toolOutput", "systemPrompt", "cacheHints", ContextUsageChart.freeName])
    #expect(sectors.map(\.tokens) == [50_000, 30_000, 10_000, 500, 110_000])
    #expect(
      sectors.map(\.fill) == [
        .palette(.green), .palette(.red), .palette(.blue), ContextUsageChart.unknownPartFill, .free,
      ])
  }

  /// A production change that fails this test: a use with no breakdown does
  /// not give the two sectors of the used and the free space.
  @Test func aUseWithNoBreakdownGivesTheUsedAndTheFreeSector() {
    let chart = ContextUsageChart(usage: UsageUpdate(size: 200_000, used: 90_000))

    #expect(chart.sectors.map(\.name) == [ContextUsageChart.usedName, ContextUsageChart.freeName])
    #expect(chart.sectors.map(\.tokens) == [90_000, 110_000])
    #expect(chart.legend(locale: Self.locale).isEmpty)
  }

  /// A production change that fails this test: the legend does not give
  /// each part, largest first, with its label and its tokens.
  @Test func theLegendGivesEachPartLargestFirst() {
    #expect(
      Self.chart.legend(locale: Self.locale) == [
        "Messages  50,000", "Tool Output  30,000", "System Prompt  10,000", "cacheHints  500", "Other  -500",
      ])
  }

  /// A production change that fails this test: each known part does not
  /// have a color of its own.
  @Test func eachKnownPartHasAColorOfItsOwn() {
    let fills = ContextBreakdown.knownPartNames.map(ContextUsageChart.fill(forPart:))

    #expect(Set(fills).count == fills.count)
  }
}
