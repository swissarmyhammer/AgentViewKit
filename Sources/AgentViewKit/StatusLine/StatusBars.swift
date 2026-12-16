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
/// gauge shows in the composer of each session, with the percentage to its
/// right. The `minimal` preset hides the text: its item is a round button
/// with the gauge in its center. Before the first `usage` update, the gauge
/// of each preset is empty and has no text beside it.
///
/// The arc of the gauge is a gradient of the theme color of the gauge, the
/// style color of the `context` module, not a red-yellow-green gradient
/// (``StatusLineGauge/arcStops(of:scheme:)``, Testudo D228 (b) and (g)). The
/// thresholds of the module do not change the arc (the user, 2026-12-08).
/// They change only the style of the text references of the module, such
/// as `$percentage`.
nonisolated public enum StatusBars: StatusLinePresets {
  /// The context format of the default bar: the gauge of the context window
  /// that the session uses, and the percentage to its right. The group shows
  /// only with a percentage, so before the first `usage` update the item is
  /// the gauge only.
  private static let gaugeAndPercentageFormat: StatusLineFormat = "$gauge( $percentage%)"

  /// The context format of the `minimal` bar: the gauge only.
  private static let gaugeFormat: StatusLineFormat = "$gauge"

  /// The builtin presets: `default` and `minimal`.
  public static let builtin: [StatusLineDefinition] = [
    bar(
      name: StatusLines.defaultName,
      description: "The gauge of the context window that the session uses, with the used percentage to its right.",
      contextFormat: gaugeAndPercentageFormat),
    bar(
      name: "minimal",
      description: "The gauge of the context window that the session uses, as a round item with no text.",
      contextFormat: gaugeFormat),
  ]

  /// A bar preset name that is not known selects the default preset, with
  /// no problem, so the person sees the default bar and no error (the user,
  /// 2026-12-08).
  public static let unknownPresetIsDefault = true

  /// A bar that shows only the `context` module.
  ///
  /// - Parameters:
  ///   - name: The name of the preset.
  ///   - description: What the bar shows.
  ///   - contextFormat: The format of the `context` module.
  /// - Returns: The definition.
  private static func bar(
    name: String, description: String, contextFormat: StatusLineFormat
  ) -> StatusLineDefinition {
    var definition = StatusLineDefinition(name: name, description: description, format: "$context")
    definition.context.format = contextFormat
    return definition
  }
}
