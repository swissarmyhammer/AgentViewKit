import Foundation
import FoundationModelsACP
import FoundationModelsACPClient

/// The data of the context use popover of the status bar: its title, the
/// sectors of its donut and the lines of its legend (Testudo D228).
///
/// The chart reads the last `usage` update of a session. With a
/// ``ContextBreakdown``, the donut has one sector for each part with more
/// than 0 tokens, largest first, and then a sector for the free space of
/// the window. With no breakdown, the donut has a sector for the used
/// tokens and a sector for the free space. The part sectors take the steps
/// of one monochromatic ramp of the theme accent (``ContextUsageRamp``), in
/// their order: the darkest step for the largest part. The free space is a
/// neutral track, out of the ramp.
struct ContextUsageChart: Hashable, Sendable {
  /// The fill of a sector.
  enum Fill: Hashable, Sendable {
    /// A step of the ramp of the theme accent: step `index` of a ramp of
    /// `count` steps, 0 the darkest.
    case step(index: Int, count: Int)
    /// The neutral track of the free space of the window.
    case free
  }

  /// One line of the legend.
  struct LegendRow: Hashable, Sendable {
    /// The text of the line, "<label>  <tokens>".
    let text: String
    /// The fill of the sector of the part, or `nil` for a part with 0 or
    /// fewer tokens, which has no sector.
    let fill: Fill?
  }

  /// One sector of the donut.
  struct Sector: Hashable, Sendable {
    /// The raw name of the part, ``usedName`` or ``freeName``.
    let name: String
    /// The tokens of the sector, more than 0.
    let tokens: Int
    /// The fill of the sector.
    let fill: Fill
  }

  /// The name of the sector of the used tokens of a use with no breakdown.
  static let usedName = "used"

  /// The tokens of the free sector of a chart with no window size: any
  /// value more than 0 fills the whole donut.
  static let wholeTrack = 1

  /// The name of the sector of the free space of the window.
  static let freeName = "free"

  /// The tokens in the context window.
  let used: Int

  /// The size of the context window.
  let size: Int

  /// The breakdown of the update, or `nil` when it has none.
  let breakdown: ContextBreakdown?

  /// Makes the chart of a `usage` update.
  ///
  /// - Parameter usage: The update, or `nil` before the first update of the
  ///   session. With no update, the chart shows that no tokens are used,
  ///   with the whole donut free.
  init(usage: UsageUpdate?) {
    used = usage?.used ?? 0
    size = usage?.size ?? 0
    breakdown = usage.flatMap(ContextBreakdown.init(usage:))
  }

  /// The title of the popover, such as "90K of 200K tokens (45%)".
  ///
  /// - Parameter locale: The locale of the number format.
  /// - Returns: The localized title.
  func title(locale: Locale = .current) -> String {
    guard size > 0 else {
      let usedText = TokenCountText.text(used, locale: locale)
      return String(localized: "\(usedText) tokens used", bundle: .module, locale: locale)
    }
    let percentage = size > 0 ? StatusLineRenderer.percentage(used: used, size: size) : 0
    let usedText = TokenCountText.text(used, locale: locale)
    let sizeText = TokenCountText.text(size, locale: locale)
    return String(localized: "\(usedText) of \(sizeText) tokens (\(percentage)%)", bundle: .module, locale: locale)
  }

  /// The sectors of the donut: the parts with more than 0 tokens, largest
  /// first, or the used tokens when the update has no breakdown, and then
  /// the free space of the window when it is more than 0.
  var sectors: [Sector] {
    // Before the first update, or for a window of size 0, the whole donut
    // is the free track.
    guard size > 0 else { return [Sector(name: Self.freeName, tokens: Self.wholeTrack, fill: .free)] }
    let filled = filledSectors
    let free = size - used
    return free > 0 ? filled + [Sector(name: Self.freeName, tokens: free, fill: .free)] : filled
  }

  /// The lines of the legend: each part of the breakdown, largest first, as
  /// "<label>  <tokens>". A use with no breakdown has no lines.
  ///
  /// - Parameter locale: The locale of the number format.
  /// - Returns: The lines.
  func legend(locale: Locale = .current) -> [String] {
    legendRows(locale: locale).map(\.text)
  }

  /// The rows of the legend: the lines of ``legend(locale:)``, each with the
  /// fill of the sector of its part, so the chip of a row matches its
  /// sector.
  ///
  /// The parts with more than 0 tokens come first in the largest-first
  /// order, so the row at an index has the step of the sector at the same
  /// index.
  ///
  /// - Parameter locale: The locale of the number format.
  /// - Returns: The rows, largest first.
  func legendRows(locale: Locale = .current) -> [LegendRow] {
    let fills = filledSectors.map(\.fill)
    return Self.largestFirst(breakdown?.parts ?? []).enumerated().map { index, part in
      LegendRow(
        text: "\(part.label)  \(TokenCountText.text(part.tokens, locale: locale))",
        fill: fills.indices.contains(index) ? fills[index] : nil)
    }
  }

  /// The sectors of the parts with more than 0 tokens, largest first, or
  /// of the used tokens of a use with no breakdown. Each sector has the
  /// step of its place in the ramp.
  private var filledSectors: [Sector] {
    let parts: [(name: String, tokens: Int)] =
      breakdown.map { Self.largestFirst($0.parts).filter { $0.tokens > 0 }.map { ($0.name, $0.tokens) } }
      ?? (used > 0 ? [(Self.usedName, used)] : [])
    return parts.enumerated().map { index, part in
      Sector(name: part.name, tokens: part.tokens, fill: .step(index: index, count: parts.count))
    }
  }

  /// The parts, largest first. Parts with the same tokens keep the order of
  /// the breakdown.
  private static func largestFirst(_ parts: [ContextBreakdown.Part]) -> [ContextBreakdown.Part] {
    parts.enumerated()
      .sorted { ($1.element.tokens, $0.offset) < ($0.element.tokens, $1.offset) }
      .map(\.element)
  }
}
