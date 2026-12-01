import Foundation

/// The builtin status bars: the presets of the `statusbar` setting, the
/// status bar of the composer (Testudo ^1c29x01, D228).
///
/// A status bar is a ``StatusLineDefinition``, with the modules and the
/// rules of the status line. Its presets are not the presets of the status
/// line (``StatusLines``). The accessory row of the composer
/// (``DefaultPromptAccessory``) shows each module of the bar as one glass
/// item.
///
/// With no `statusbar` key, the `default` preset applies, so the context
/// gauge shows in the composer of each session. Before the first `usage`
/// update, the gauge is empty (0%) and the item shows no percentage.
nonisolated public enum StatusBars: StatusLinePresets {
  /// The context format of the default bar: the gauge of the context
  /// window that the session uses, then its percentage. The percentage and
  /// its `%` are in a group, so before the first `usage` update the item
  /// shows the empty gauge alone, with no bare `%` (^2k787hf).
  static let gaugeAndPercentageFormat: StatusLineFormat = "$gauge( $percentage%)"

  /// The context format of the minimal bar: only the gauge of the context
  /// window that the session uses.
  static let gaugeFormat: StatusLineFormat = "$gauge"

  /// The builtin presets: `default` and `minimal`.
  public static let builtin: [StatusLineDefinition] = [
    contextBar(
      name: StatusLines.defaultName,
      description:
        "The gauge and the percentage of the context window that the session uses, in the color of its threshold.",
      format: gaugeAndPercentageFormat,
      thresholds: ContextModule().thresholds),
    contextBar(
      name: "minimal",
      description: "The gauge of the context window that the session uses, with no threshold color.",
      format: gaugeFormat,
      thresholds: []),
  ]

  /// A bar that shows only the `context` module.
  ///
  /// - Parameters:
  ///   - name: The name of the preset.
  ///   - description: What the preset shows.
  ///   - format: The format of the `context` module.
  ///   - thresholds: The styles of the gauge and of the percentage, in
  ///     order.
  /// - Returns: The preset.
  private static func contextBar(
    name: String, description: String, format: StatusLineFormat, thresholds: [ContextModule.Threshold]
  ) -> StatusLineDefinition {
    var definition = StatusLineDefinition(name: name, description: description, format: "$context")
    definition.context.format = format
    definition.context.thresholds = thresholds
    return definition
  }
}
