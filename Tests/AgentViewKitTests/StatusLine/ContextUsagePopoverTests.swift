import AgentViewKitTestSupport
import EditorTestSupport
import Foundation
import FoundationModelsACP
import SwiftUI
import Testing

@testable import AgentViewKit

/// The content of the popover of the context gauge: the title, the donut
/// and the legend (Testudo D228).
///
/// Each test reads the accessibility tree of the content in a window that
/// is never ordered in (``ControlProbe``), so no test shows a window or
/// takes the focus.
@MainActor @Suite struct ContextUsagePopoverTests {
  /// The locale of the number format of the texts.
  static let locale = Locale(identifier: "en_US")

  /// The title of a use of 90,000 of 200,000 tokens.
  static let title = "90,000 of 200,000 tokens (45%)"

  /// The content for `usage`, in ``locale``.
  ///
  /// - Parameter usage: The `usage` update.
  /// - Returns: The content.
  static func popover(_ usage: UsageUpdate) -> some View {
    ContextUsagePopover(usage: usage).environment(\.locale, locale)
  }

  /// The values of the static texts of `view`, in the order of the
  /// accessibility tree. A static text of SwiftUI gives its text as its
  /// value.
  ///
  /// - Parameter view: The view to lay out.
  /// - Returns: The values.
  static func textValues(in view: some View) async -> [String] {
    await ControlProbe.host(view) { hosting in
      accessibilityNodes(of: hosting).flatMap { accessibilitySubtree(of: $0) }.compactMap(accessibilityValue(of:))
    }
  }

  /// A production change that fails this test: the popover does not show
  /// the title of the chart.
  @Test func thePopoverShowsTheTitle() async {
    let title = await ControlProbe.read(ContextUsagePopover.titleIdentifier, in: Self.popover(ContextUsageChartTests.usage)) {
      accessibilityValue(of: $0)
    }

    #expect(title == Self.title)
  }

  /// A production change that fails this test: the popover does not show
  /// the legend lines of the chart, largest first.
  @Test func thePopoverShowsTheLegendLargestFirst() async {
    let legend = ContextUsageChartTests.chart.legend(locale: Self.locale)

    let values = await Self.textValues(in: Self.popover(ContextUsageChartTests.usage))

    #expect(values.filter(legend.contains) == legend)
  }

  /// A production change that fails this test: a use with no breakdown
  /// shows no title, or shows no donut.
  @Test func aUseWithNoBreakdownShowsTheTitleAndTheDonut() async {
    let usage = UsageUpdate(size: 200_000, used: 90_000)

    let identifiers = await ControlProbe.host(Self.popover(usage)) { hosting in
      [ContextUsagePopover.titleIdentifier, ContextUsagePopover.donutIdentifier].map {
        accessibilityElements(identifiedAs: $0, under: hosting, includingScrollAreas: false).count
      }
    }

    #expect(identifiers == [1, 1])
  }
}
