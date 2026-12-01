import Foundation

/// The builtin status bars: the presets of the `statusbar` setting, the
/// status bar of the composer (Testudo ^1c29x01, D228).
///
/// A status bar is a ``StatusLineDefinition``, with the modules and the
/// rules of the status line. Its presets are not the presets of the status
/// line (``StatusLines``). The accessory row of the composer
/// (``DefaultPromptAccessory``) shows each module of the bar as one glass
/// item.
nonisolated public enum StatusBars: StatusLinePresets {
  /// The context format of the default bar: the percentage of the context
  /// window that the session uses.
  static let percentageFormat: StatusLineFormat = "$percentage%"

  /// The builtin presets: `default` and `minimal`.
  public static let builtin: [StatusLineDefinition] = [
    contextBar(
      name: StatusLines.defaultName,
      description: "The percentage of the context window that the session uses, in the color of its threshold.",
      thresholds: ContextModule().thresholds),
    contextBar(
      name: "minimal",
      description: "The percentage of the context window that the session uses, with no threshold color.",
      thresholds: []),
  ]

  /// A bar that shows only the `context` module, with the context format
  /// ``percentageFormat``.
  ///
  /// - Parameters:
  ///   - name: The name of the preset.
  ///   - description: What the preset shows.
  ///   - thresholds: The styles of the percentage, in order.
  /// - Returns: The preset.
  private static func contextBar(
    name: String, description: String, thresholds: [ContextModule.Threshold]
  ) -> StatusLineDefinition {
    var definition = StatusLineDefinition(name: name, description: description, format: "$context")
    definition.context.format = percentageFormat
    definition.context.thresholds = thresholds
    return definition
  }
}
