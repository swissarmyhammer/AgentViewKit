import Foundation
import Testing

@testable import AgentViewKit

/// The `$gauge` reference of the `context` module: a gauge span of the
/// used fraction of the context window (^weywm7x).
@Suite struct StatusLineGaugeTests {
  /// The size of the context window of the tests.
  static let size = 200

  /// The renderer of the `context` module with the format `$gauge`.
  ///
  /// - Parameters:
  ///   - used: The tokens in the context window, or `nil` for no `usage`
  ///     update.
  ///   - size: The size of the context window, or `nil`.
  /// - Returns: The runs of the module, or `nil` when it shows nothing.
  static func gaugeSpans(used: Int?, size: Int? = size) throws -> [StatusLineSpan]? {
    var definition = StatusLines.defaultDefinition
    definition.context.format = try StatusLineFormat(parsing: "$gauge")
    let input = StatusLineInput(contextUsed: used, contextSize: size)
    return StatusLineRenderer.moduleSpans(.context, definition: definition, input: input)
  }

  /// A production change that fails this test: the context module does not
  /// list `gauge` in its references, so a setting with `$gauge` does not
  /// decode.
  @Test func aSettingWithTheGaugeReferenceDecodes() throws {
    let json = Data(#"{"format": "$gauge"}"#.utf8)

    let module = try JSONDecoder().decode(ContextModule.self, from: json)

    #expect(module.format.references == ["gauge"])
  }

  /// A production change that fails this test: the renderer gives the
  /// gauge the size over the tokens, and not the tokens over the size.
  @Test func theGaugeHasTheUsedFractionOfTheContext() throws {
    let spans = try Self.gaugeSpans(used: 50)

    #expect(spans?.map(\.content) == [.gauge(fraction: 0.25, percentage: 25)])
  }

  /// A production change that fails this test: the renderer does not clamp
  /// the fraction, so the gauge of a full context is more than full.
  @Test func theGaugeOfAContextAboveItsSizeIsFull() throws {
    let spans = try Self.gaugeSpans(used: Self.size * 2)

    #expect(spans?.map(\.content) == [.gauge(fraction: 1, percentage: 200)])
  }

  /// A production change that fails this test: the span factory does not
  /// clamp a fraction below 0.
  @Test func aGaugeBelowZeroIsEmpty() {
    let span = StatusLineSpan.gauge(fraction: -0.5, .plain)

    #expect(span.content == .gauge(fraction: 0, percentage: 0))
  }

  /// A production change that fails this test: the span factory keeps a
  /// fraction that is not a number, and the gauge draws nothing.
  @Test func aGaugeOfNoNumberIsEmpty() {
    let span = StatusLineSpan.gauge(fraction: .nan, .plain)

    #expect(span.content == .gauge(fraction: 0, percentage: 0))
  }

  /// A production change that fails this test: the module shows nothing
  /// before the first `usage` update, and not an empty gauge (the user,
  /// 2026-12-01: "on by default"), or the empty gauge has a percentage,
  /// such as "0%" on a forked session whose real use is 8% (the user,
  /// 2026-12-03: "clearly wrong").
  @Test func theGaugeWithNoUsageIsEmptyAndHasNoPercentage() throws {
    let spans = try Self.gaugeSpans(used: nil, size: nil)

    #expect(spans?.map(\.content) == [.gauge(fraction: 0, percentage: nil)])
  }

  /// A production change that fails this test: a context of size 0 divides
  /// by 0, shows nothing, or shows a percentage.
  @Test func theGaugeOfAContextOfSizeZeroIsEmptyAndHasNoPercentage() throws {
    let spans = try Self.gaugeSpans(used: 10, size: 0)

    #expect(spans?.map(\.content) == [.gauge(fraction: 0, percentage: nil)])
  }

  /// A production change that fails this test: the `$percentage` text of
  /// the module shows "0" before the first `usage` update.
  @Test func thePercentageTextWithNoUsageIsEmpty() throws {
    var definition = StatusLines.defaultDefinition
    definition.context.format = try StatusLineFormat(parsing: "$gauge$percentage")

    let spans = StatusLineRenderer.moduleSpans(.context, definition: definition, input: StatusLineInput())

    #expect(spans?.map(\.content) == [.gauge(fraction: 0, percentage: nil)])
  }

  /// A production change that fails this test: VoiceOver reads a use of
  /// "0%" for a gauge with no `usage` update, and not that the use is not
  /// known yet.
  @Test func theGaugeWithNoUsageGivesNoPercentageToVoiceOver() {
    let span = StatusLineSpan(.gauge(fraction: 0, percentage: nil), style: .plain)

    #expect(span.accessibilityValue == "No context use yet")
    #expect(span.plainText == "")
  }

  /// A production change that fails this test: the default format of the
  /// module shows its symbol and a bare `%` before the first `usage`
  /// update, because the gauge makes the module show.
  @Test func theDefaultFormatWithNoUsageShowsNothing() {
    let spans = StatusLineRenderer.moduleSpans(
      .context, definition: StatusLines.defaultDefinition, input: StatusLineInput())

    #expect(spans == nil)
  }

  /// A production change that fails this test: a disabled module shows an
  /// empty gauge before the first `usage` update.
  @Test func aDisabledModuleShowsNoGauge() throws {
    var definition = StatusLines.defaultDefinition
    definition.context.format = try StatusLineFormat(parsing: "$gauge")
    definition.context.disabled = true

    let spans = StatusLineRenderer.moduleSpans(.context, definition: definition, input: StatusLineInput())

    #expect(spans == nil)
  }

  /// The tokens of a context of ``size`` and the style of the threshold
  /// of the text at that use, with the default thresholds: below 50% green,
  /// below 80% yellow, below 101% red, and the module style above.
  nonisolated static let thresholdStyles: [(Int, StatusLineStyle)] = [
    (0, "green"), (98, "green"), (100, "yellow"), (158, "yellow"), (160, "red"), (200, "red"), (204, "secondary"),
  ]

  /// A production change that fails this test: the gauge takes the style
  /// of the threshold of its percentage, so its arc is green, yellow or red
  /// again (the user, 2026-12-08: "let's use the theme color gradient and
  /// not r y g").
  @Test(arguments: thresholdStyles)
  func theGaugeKeepsTheStyleOfTheModuleAtEachUse(used: Int, _ threshold: StatusLineStyle) throws {
    let spans = try Self.gaugeSpans(used: used)

    #expect(spans?.map(\.style) == [ContextModule().style])
  }

  /// A production change that fails this test: the thresholds no longer
  /// give their style to the text of the module, such as `$percentage`.
  @Test(arguments: thresholdStyles)
  func thePercentageTakesTheStyleOfItsThreshold(used: Int, threshold: StatusLineStyle) throws {
    var definition = StatusLines.defaultDefinition
    definition.context.format = try StatusLineFormat(parsing: "$gauge$percentage")
    let input = StatusLineInput(contextUsed: used, contextSize: Self.size)

    let spans = StatusLineRenderer.moduleSpans(.context, definition: definition, input: input)

    #expect(spans?.map(\.style) == [ContextModule().style, threshold])
  }

  /// A production change that fails this test: the gauge with no usage
  /// takes the style of the threshold of 0%, and not the style of the
  /// module.
  @Test func theGaugeWithNoUsageKeepsTheStyleOfTheModule() throws {
    let spans = try Self.gaugeSpans(used: nil, size: nil)

    #expect(spans?.map(\.style) == [ContextModule().style])
  }

  /// A production change that fails this test: the plain text of a gauge
  /// is empty, so the label of the line and a copy of it lose the use.
  @Test func thePlainTextOfAGaugeIsItsPercentage() {
    let span = StatusLineSpan.gauge(fraction: 0.42, .plain)

    #expect(span.plainText == "42%")
  }

  /// A production change that fails this test: the gauge has no
  /// accessibility value, so VoiceOver reads no use.
  @Test func theAccessibilityValueOfAGaugeTellsTheUse() {
    let span = StatusLineSpan.gauge(fraction: 0.42, .plain)

    #expect(span.accessibilityValue == "42% of context used")
  }

  /// A production change that fails this test: the gauge rounds the
  /// fraction 29/200, which is a little below 0.145, to 14%, while the text
  /// rounds the counts to 15%.
  @Test func theGaugeOfAHalfwayUseHasThePercentageOfTheText() throws {
    let spans = try Self.gaugeSpans(used: 29)

    #expect(spans?.map(\.accessibilityValue) == ["15% of context used"])
  }

  /// A production change that fails this test: the empty gauge of a session
  /// with no usage has no accessibility value, or tells a use of 0% that is
  /// not known (the user, 2026-12-03).
  @Test func theAccessibilityValueOfAnEmptyGaugeTellsNoUseYet() throws {
    let spans = try Self.gaugeSpans(used: nil, size: nil)

    #expect(spans?.map(\.accessibilityValue) == ["No context use yet"])
  }

  /// A production change that fails this test: a text run gives an
  /// accessibility value of its own.
  @Test func aTextRunHasNoAccessibilityValue() {
    let span = StatusLineSpan.text("Kit", .plain)

    #expect(span.accessibilityValue == nil)
  }
}
