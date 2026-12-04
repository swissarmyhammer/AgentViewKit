import Charts
import EditorStyle
import EditorTheme
import FoundationModelsACP
import SwiftUI

/// The content of the popover of the context gauge of the status bar
/// (Testudo D228): the use of the context window of the last `usage`
/// update of a session.
///
/// The content shows, from the top:
///
/// - the title of ``ContextUsageChart``, such as "90,000 of 200,000 tokens
///   (45%)";
/// - a donut chart of Swift Charts with one sector for each sector of the
///   chart: the part sectors in the steps of the ramp of the theme accent
///   (``ContextUsageRamp``), the darkest step for the largest part, and the
///   free space as a neutral track;
/// - the legend, one row for each part, largest first. The chip of a row
///   has the step of the sector of its part. A part with 0 or fewer tokens
///   has no sector, so its row has a clear space in place of a chip, and
///   its text stays in line with the other rows.
///
/// The title and the legend stand at the leading edge. The donut is
/// centered in the width of the content, which is the width of the widest
/// part (the user, 2026-12-04: "graph should be centered").
///
/// With no breakdown, the donut has the used sector (the one step of the
/// ramp) and the free track, and the content shows no legend.
///
/// The donut is one accessibility element with the label "Context Use by
/// Part": the title and the legend rows give the same data as text. Each
/// legend row is one element with the text of its line. The content has no
/// outer padding; the popover gives it its margin.
struct ContextUsagePopover: View {
  /// The accessibility identifier of the title.
  static let titleIdentifier = "context-usage-title"

  /// The accessibility identifier of the donut.
  static let donutIdentifier = "context-usage-donut"

  /// The diameter of the donut, in points.
  static let donutSize: CGFloat = 160

  /// The inner radius of the donut, as a fraction of its outer radius.
  static let innerRadiusRatio: CGFloat = 0.6

  /// The angle between two sectors, in degrees, so neighbor sectors stay
  /// apart.
  static let angularInset: CGFloat = 1

  /// The diameter of the color chip of a legend row, in points.
  static let chipSize: CGFloat = 10

  /// The opacity of the secondary color in the track of the free space.
  static let trackOpacity = 0.2

  /// The `usage` update to show, or `nil` before the first update.
  let usage: UsageUpdate?

  @Environment(\.locale) private var locale
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.themeAccent) private var themeAccent
  @Environment(\.editorTheme) private var editorTheme
  @Environment(\.editorStyle) private var editorStyle

  /// The environment of the view, to resolve the theme accent.
  @Environment(\.self) private var environment

  var body: some View {
    let chart = ContextUsageChart(usage: usage)
    let palette = Palette(steps: rampSteps(of: chart), accent: themeAccent)
    // One column as wide as the widest part. The cell of the donut puts it
    // in the center of that width; the other cells keep the leading edge.
    Grid(alignment: .leading, verticalSpacing: editorStyle.spacing.m) {
      Text(verbatim: chart.title(locale: locale))
        .font(editorTheme.font(for: .ui, style: .headline))
        .accessibilityIdentifier(Self.titleIdentifier)
      donut(chart, palette: palette)
        .gridCellAnchor(.center)
      legend(chart, palette: palette)
    }
    .fixedSize()
  }

  /// The colors of the fills of one chart.
  struct Palette {
    /// The steps of the ramp of the theme accent, the darkest first.
    let steps: [Color]

    /// The theme accent, for a step that the ramp does not have.
    let accent: Color

    /// The color of a fill.
    ///
    /// - Parameter fill: The fill.
    /// - Returns: The step of the ramp, or the neutral track of the free
    ///   space.
    func color(of fill: ContextUsageChart.Fill) -> Color {
      switch fill {
      case .step(let index, _): steps.indices.contains(index) ? steps[index] : accent
      case .free: Color.secondary.opacity(ContextUsagePopover.trackOpacity)
      }
    }
  }

  /// The steps of the ramp of the part sectors of a chart, in the color
  /// scheme of the view.
  ///
  /// - Parameter chart: The chart.
  /// - Returns: One color for each part sector, the darkest first.
  private func rampSteps(of chart: ContextUsageChart) -> [Color] {
    let count = chart.sectors.filter { $0.fill != .free }.count
    return ContextUsageRamp.colors(of: themeAccent.resolve(in: environment), count: count, scheme: colorScheme)
      .map { Color($0) }
  }

  /// The donut of the chart.
  ///
  /// - Parameters:
  ///   - chart: The chart.
  ///   - palette: The colors of the fills.
  /// - Returns: One sector mark for each sector.
  private func donut(_ chart: ContextUsageChart, palette: Palette) -> some View {
    let tokensLabel = String(localized: "Tokens", bundle: .module)
    return Chart(Array(chart.sectors.enumerated()), id: \.offset) { _, sector in
      SectorMark(
        angle: .value(tokensLabel, sector.tokens), innerRadius: .ratio(Self.innerRadiusRatio),
        angularInset: Self.angularInset
      )
      .foregroundStyle(palette.color(of: sector.fill))
    }
    .chartLegend(.hidden)
    .frame(width: Self.donutSize, height: Self.donutSize)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(String(localized: "Context Use by Part", bundle: .module)))
    .accessibilityIdentifier(Self.donutIdentifier)
  }

  /// The legend of the chart: one row for each part, largest first.
  ///
  /// - Parameters:
  ///   - chart: The chart.
  ///   - palette: The colors of the fills.
  /// - Returns: The rows.
  private func legend(_ chart: ContextUsageChart, palette: Palette) -> some View {
    VStack(alignment: .leading, spacing: editorStyle.spacing.xs) {
      ForEach(Array(chart.legendRows(locale: locale).enumerated()), id: \.offset) { _, row in
        HStack(spacing: editorStyle.spacing.s) {
          chip(row.fill.map(palette.color(of:)))
          Text(verbatim: row.text).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
      }
    }
    .font(editorTheme.font(for: .ui, style: StatusLineContent.textStyle))
  }

  /// The color chip of a legend row.
  ///
  /// - Parameter color: The color of the sector of the part, or `nil` for a
  ///   part with no sector.
  /// - Returns: A circle in the color, or a clear space of the same size.
  private func chip(_ color: Color?) -> some View {
    Circle()
      .fill(color ?? .clear)
      .frame(width: Self.chipSize, height: Self.chipSize)
      .accessibilityHidden(true)
  }
}
