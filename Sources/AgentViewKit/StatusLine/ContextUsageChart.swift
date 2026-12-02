import EditorTheme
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
/// tokens and a sector for the free space. Each part has a fixed entry of
/// the terminal palette of the theme, so a part has the same color in each
/// chart.
struct ContextUsageChart: Hashable, Sendable {
  /// The fill of a sector.
  enum Fill: Hashable, Sendable {
    /// An entry of the terminal palette of the theme.
    case palette(TerminalPalette.Entry)
    /// The neutral fill of the free space of the window.
    case free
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

  /// The name of the sector of the free space of the window.
  static let freeName = "free"

  /// The fill of the used sector of a use with no breakdown.
  static let usedFill = Fill.palette(.blue)

  /// The fill of each part with a name that is not known.
  static let unknownPartFill = Fill.palette(.brightMagenta)

  /// The tokens in the context window.
  let used: Int

  /// The size of the context window.
  let size: Int

  /// The breakdown of the update, or `nil` when it has none.
  let breakdown: ContextBreakdown?

  /// Makes the chart of a `usage` update.
  ///
  /// - Parameter usage: The update.
  init(usage: UsageUpdate) {
    used = usage.used
    size = usage.size
    breakdown = ContextBreakdown(usage: usage)
  }

  /// The title of the popover, such as "90,000 of 200,000 tokens (45%)".
  ///
  /// - Parameter locale: The locale of the number format.
  /// - Returns: The localized title.
  func title(locale: Locale = .current) -> String {
    let percentage = size > 0 ? StatusLineRenderer.percentage(used: used, size: size) : 0
    let usedText = used.formatted(.number.locale(locale))
    let sizeText = size.formatted(.number.locale(locale))
    return String(localized: "\(usedText) of \(sizeText) tokens (\(percentage)%)", bundle: .module, locale: locale)
  }

  /// The sectors of the donut: the parts with more than 0 tokens, largest
  /// first, or the used tokens when the update has no breakdown, and then
  /// the free space of the window when it is more than 0.
  var sectors: [Sector] {
    let filled: [Sector]
    if let breakdown {
      filled = Self.largestFirst(breakdown.parts).filter { $0.tokens > 0 }.map {
        Sector(name: $0.name, tokens: $0.tokens, fill: Self.fill(forPart: $0.name))
      }
    } else {
      filled = used > 0 ? [Sector(name: Self.usedName, tokens: used, fill: Self.usedFill)] : []
    }
    let free = size - used
    return free > 0 ? filled + [Sector(name: Self.freeName, tokens: free, fill: .free)] : filled
  }

  /// The lines of the legend: each part of the breakdown, largest first, as
  /// "<label>  <tokens>". A use with no breakdown has no lines.
  ///
  /// - Parameter locale: The locale of the number format.
  /// - Returns: The lines.
  func legend(locale: Locale = .current) -> [String] {
    Self.largestFirst(breakdown?.parts ?? []).map {
      "\($0.label)  \($0.tokens.formatted(.number.locale(locale)))"
    }
  }

  /// The fixed fill of a part.
  ///
  /// - Parameter name: The raw name of the part.
  /// - Returns: The palette entry of a known part, or ``unknownPartFill``.
  static func fill(forPart name: String) -> Fill {
    switch name {
    case "systemPrompt": .palette(.blue)
    case "toolDefinitions": .palette(.magenta)
    case "agentInstructions": .palette(.cyan)
    case "messages": .palette(.green)
    case "toolCalls": .palette(.yellow)
    case "toolOutput": .palette(.red)
    case "attachments": .palette(.brightBlue)
    case ContextBreakdown.otherPartName: .palette(.brightBlack)
    default: unknownPartFill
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
