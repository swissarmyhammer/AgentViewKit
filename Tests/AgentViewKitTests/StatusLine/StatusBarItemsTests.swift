import Foundation
import FoundationModelsACP
@testable import AgentViewKit
import Testing

/// The items of the status bar of the composer: each module of the rendered
/// bar is one item, and the bar reads the working folder only when a module
/// of its format needs it (Testudo ^1c29x01, D228).
@Suite struct StatusBarItemsTests {
  /// The size of the context window of the input, in tokens.
  static let contextSize = 200_000

  /// The tokens of the context window that the input uses: 24 %.
  static let contextUsed = 48_000

  /// A production change that fails this test: the bar shows the literal
  /// text of its format as an item, or no item for a module.
  @Test func eachModuleIsOneItemAndLiteralTextIsNoItem() throws {
    var definition = StatusBars.defaultDefinition
    definition.format = "$context | $model"
    let input = StatusLineInput(modelName: "Opus", contextUsed: Self.contextUsed, contextSize: Self.contextSize)

    let items = StatusBarItems.items(of: StatusLineRenderer.render(definition, input: input))

    #expect(items.map(\.module) == [.context, .model])
  }

  /// A production change that fails this test: the default bar does not
  /// show the gauge and the percentage of the context window.
  @Test func theDefaultBarShowsTheGaugeAndThePercentageOfTheContextWindow() {
    let input = StatusLineInput(contextUsed: Self.contextUsed, contextSize: Self.contextSize)

    let items = StatusBarItems.items(of: StatusLineRenderer.render(StatusBars.defaultDefinition, input: input))

    #expect(items.map(\.spans) == [[.gauge(fraction: 0.24, "green"), .text(" ", "green"), .text("24", "green"), .text("%", "green")]])
  }

  /// A production change that fails this test: before the first `usage`
  /// update, the default bar shows no item, or it shows the empty gauge
  /// with no percentage, so the item reads as an empty switch and not as a
  /// meter (the user, 2026-12-02).
  @Test func theDefaultBarWithNoUsageShowsTheEmptyGaugeAndZeroPercent() {
    let items = StatusBarItems.items(of: StatusLineRenderer.render(StatusBars.defaultDefinition, input: StatusLineInput()))

    #expect(
      items.map(\.spans) == [[.gauge(fraction: 0, "green"), .text(" ", "green"), .text("0", "green"), .text("%", "green")]])
  }

  /// A production change that fails this test: a bar with no value shows
  /// an empty item.
  @Test func aBarWithNoValueHasNoItem() {
    var definition = StatusBars.defaultDefinition
    definition.context.format = "$percentage%"

    let items = StatusBarItems.items(of: StatusLineRenderer.render(definition, input: StatusLineInput()))

    #expect(items.isEmpty)
  }

  /// A production change that fails this test: the default bar reads the
  /// git state and the files of the folder, which it does not show.
  @Test func theDefaultBarReadsNoFolder() {
    #expect(!StatusBars.defaultDefinition.readsFolder)
  }

  /// A production change that fails this test: a format with a git module
  /// gets no git state.
  @Test func aFormatWithAGitModuleReadsTheFolder() {
    var definition = StatusBars.defaultDefinition
    definition.format = "$context $git_branch"

    #expect(definition.readsFolder)
  }

  /// A production change that fails this test: the default status line
  /// gets no folder data.
  @Test func theDefaultStatusLineReadsTheFolder() {
    #expect(StatusLines.defaultDefinition.readsFolder)
  }

  /// A production change that fails this test: the item of the gauge gives
  /// no accessibility value, or an item with no gauge and no help gives one.
  @Test func theAccessibilityValueOfAnItemIsTheUseOfItsGauge() {
    var definition = StatusBars.defaultDefinition
    definition.format = "$context | $model"
    let input = StatusLineInput(modelName: "Opus", contextUsed: Self.contextUsed, contextSize: Self.contextSize)

    let items = StatusBarItems.items(of: StatusLineRenderer.render(definition, input: input))

    #expect(items.map(StatusBarItems.accessibilityValue(of:)) == ["24% of context used", nil])
  }

  /// A production change that fails this test: the context item has no
  /// hover text with the use of the window, or another item has one.
  @Test func theContextItemHasTheUseOfTheWindowAsItsHelpText() {
    let usage = UsageUpdate(size: 200_000, used: 90_000)
    let locale = Locale(identifier: "en_US")

    #expect(
      StatusBarItems.helpText(for: .context, usage: usage, locale: locale) == "90,000 of 200,000 tokens (45%)")
    #expect(StatusBarItems.helpText(for: .context, usage: nil, locale: locale) == nil)
    #expect(StatusBarItems.helpText(for: .model, usage: usage, locale: locale) == nil)
  }
}

