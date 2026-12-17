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
    #expect(Self.chart.title(locale: Self.locale) == "90K of 200K tokens (45%)")
  }

  /// A production change that fails this test: the sectors are not the
  /// parts with tokens, largest first, then the free space.
  @Test func theSectorsAreThePartsLargestFirstThenTheFreeSpace() {
    let sectors = Self.chart.sectors

    #expect(sectors.map(\.name) == ["messages", "toolOutput", "systemPrompt", "cacheHints", ContextUsageChart.freeName])
    #expect(sectors.map(\.tokens) == [50_000, 30_000, 10_000, 500, 110_000])
  }

  /// A production change that fails this test: the part sectors do not
  /// take the steps of one ramp in their order, darkest first, or the free
  /// space is a step of the ramp.
  @Test func thePartSectorsTakeTheStepsOfOneRampAndTheFreeSpaceIsTheTrack() {
    #expect(
      Self.chart.sectors.map(\.fill) == [
        .step(index: 0, count: 4), .step(index: 1, count: 4), .step(index: 2, count: 4),
        .step(index: 3, count: 4), .free,
      ])
  }

  /// A production change that fails this test: a use with no breakdown does
  /// not give the two sectors of the used and the free space.
  @Test func aUseWithNoBreakdownGivesTheUsedAndTheFreeSector() {
    let chart = ContextUsageChart(usage: UsageUpdate(size: 200_000, used: 90_000))

    #expect(chart.sectors.map(\.name) == [ContextUsageChart.usedName, ContextUsageChart.freeName])
    #expect(chart.sectors.map(\.tokens) == [90_000, 110_000])
    #expect(chart.sectors.map(\.fill) == [.step(index: 0, count: 1), .free])
    #expect(chart.legend(locale: Self.locale).isEmpty)
  }

  /// A production change that fails this test: the title writes a count in
  /// full digits, and not by the ``TokenCountText`` rule.
  @Test func theTitleWritesTheWindowAndTheUseByTheTokenCountRule() {
    let chart = ContextUsageChart(usage: UsageUpdate(size: 131_072, used: 48_213))

    #expect(chart.title(locale: Self.locale) == "48K of 128K tokens (37%)")
    #expect(
      ContextUsageChart(usage: UsageUpdate(size: 0, used: 1_500_000)).title(locale: Self.locale)
        == "1.5M tokens used")
  }

  /// A production change that fails this test: the legend does not give
  /// each part, largest first, with its label and its tokens.
  @Test func theLegendGivesEachPartLargestFirst() {
    #expect(
      Self.chart.legend(locale: Self.locale) == [
        "Messages  50K", "Tool Output  30K", "System Prompt  10K", "cacheHints  500", "Other  -500",
      ])
  }

  /// A production change that fails this test: a legend row does not have
  /// the fill of the sector of its part, or a part with no sector has a
  /// fill.
  @Test func eachLegendRowHasTheFillOfTheSectorOfItsPart() {
    #expect(
      Self.chart.legendRows(locale: Self.locale).map(\.fill) == [
        .step(index: 0, count: 4), .step(index: 1, count: 4), .step(index: 2, count: 4),
        .step(index: 3, count: 4), nil,
      ])
  }

  /// A production change that fails this test: before the first `usage`
  /// update the chart has no title, or no donut: it must show that no tokens
  /// are used, with the whole donut free.
  @Test func aChartWithNoUsageShowsNoTokensUsedAndAFreeDonut() {
    let chart = ContextUsageChart(usage: nil)

    #expect(chart.title(locale: Self.locale) == "0 tokens used")
    #expect(chart.sectors.map(\.fill) == [.free])
    #expect(chart.legend(locale: Self.locale).isEmpty)
  }
}

