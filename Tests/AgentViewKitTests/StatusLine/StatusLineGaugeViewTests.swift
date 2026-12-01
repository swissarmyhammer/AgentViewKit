import AgentViewKitTestSupport
import AppKit
import EditorTestSupport
import SwiftUI
import Testing

@testable import AgentViewKit

/// The status line draws the `$gauge` reference of the `context` module as
/// a SwiftUI `Gauge` with an accessibility value (^weywm7x).
///
/// Each test reads the accessibility tree of a line in a window that is
/// never ordered in (``ControlProbe``), so no test shows a window or takes
/// the focus.
@MainActor @Suite struct StatusLineGaugeViewTests {
  /// The tokens in the context window of the line.
  static let used = 42

  /// The size of the context window of the line.
  static let size = 100

  /// The accessibility identifier of the `context` module.
  static let contextIdentifier = StatusLineView.identifier(for: .context)

  /// A line that shows only the `context` module, with the format
  /// `$gauge`.
  ///
  /// - Parameters:
  ///   - used: The tokens in the context window, or `nil` for no `usage`
  ///     update.
  ///   - size: The size of the context window, or `nil`.
  /// - Returns: The line.
  static func gaugeLine(used: Int?, size: Int?) throws -> some View {
    var definition = StatusLines.defaultDefinition
    definition.format = try StatusLineFormat(parsing: "$context")
    definition.context.format = try StatusLineFormat(parsing: "$gauge")
    return StatusLineContent(
      input: StatusLineInput(contextUsed: used, contextSize: size), definition: definition, path: [],
      rootTitle: nil, select: { _ in })
  }

  /// A production change that fails this test: the line draws the gauge
  /// with no accessibility value, so VoiceOver reads no use.
  @Test func theGaugeGivesTheUseAsTheValueOfTheModule() async throws {
    let line = try Self.gaugeLine(used: Self.used, size: Self.size)

    let value = await ControlProbe.read(Self.contextIdentifier, in: line, accessibilityValue(of:))

    #expect(value == "42% of context used")
  }

  /// A production change that fails this test: the line draws nothing for
  /// a session with no `usage` update, and not an empty gauge.
  @Test func theEmptyGaugeGivesZeroAsTheValueOfTheModule() async throws {
    let line = try Self.gaugeLine(used: nil, size: nil)

    let value = await ControlProbe.read(Self.contextIdentifier, in: line, accessibilityValue(of:))

    #expect(value == "0% of context used")
  }

  /// A production change that fails this test: the size of the circular
  /// capacity style of macOS changes, so the gauge does not scale to the
  /// height of one line.
  @Test func theCircularCapacityStyleHasTheSideThatTheGaugeScales() {
    let gauge = Gauge(value: StatusLineSpan.fullGauge) { EmptyView() }.gaugeStyle(.accessoryCircularCapacity)

    let size = NSHostingView(rootView: gauge).fittingSize

    #expect(size == CGSize(width: StatusLineGauge.styleSide, height: StatusLineGauge.styleSide))
  }

  /// A production change that fails this test: the gauge row puts the text
  /// runs after a gauge into the text before it, so the order of the line
  /// changes.
  @Test func theSegmentsKeepTheOrderOfTheRuns() {
    let spans: [StatusLineSpan] = [
      .text("A", .plain), .gauge(fraction: 0.5, "green"), .text(" ", .plain), .text("B", .plain),
    ]

    let segments = StatusLineGaugeSegment.segments(of: spans)

    #expect(
      segments == [
        .text([.text("A", .plain)]), .gauge(fraction: 0.5, percentage: 50, style: "green"),
        .text([.text(" ", .plain), .text("B", .plain)]),
      ])
  }
}
