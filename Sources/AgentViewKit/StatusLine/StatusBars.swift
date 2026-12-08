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
/// update, the gauge is empty and shows no text in its center.
///
/// The arc of the gauge is a gradient of the theme color of the gauge, the
/// style color of the `context` module, not a red-yellow-green gradient
/// (``StatusLineGauge/arcStops(of:scheme:)``, Testudo D228 (b) and (g)). The
/// thresholds of the module do not change the arc (the user, 2026-12-08).
/// They change only the style of the text references of the module, such
/// as `$percentage`.
nonisolated public enum StatusBars: StatusLinePresets {
  /// The context format of both bars: the gauge of the context window that
  /// the session uses. The gauge of a bar shows the percentage in its
  /// center (``SwiftUI/EnvironmentValues/statusLineGaugeShowsValue``), so
  /// the format has no `$percentage` (the user, 2026-12-02).
  static let gaugeFormat: StatusLineFormat = "$gauge"

  /// The builtin presets: `default` and `minimal`.
  public static let builtin: [StatusLineDefinition] = [
    contextBar(
      name: StatusLines.defaultName,
      description:
        "The gauge of the context window that the session uses, with the percentage in its center. Its arc is a "
        + "gradient of the theme color of the gauge, the style color of the module.",
      format: gaugeFormat,
      thresholds: ContextModule().thresholds),
    contextBar(
      name: "minimal",
      description:
        "The gauge of the context window that the session uses, with the percentage in its center. Its arc is a "
        + "gradient of the theme color of the gauge, the style color of the module.",
      format: gaugeFormat,
      thresholds: []),
  ]

  /// A bar that shows only the `context` module.
  ///
  /// - Parameters:
  ///   - name: The name of the preset.
  ///   - description: What the preset shows.
  ///   - format: The format of the `context` module.
  ///   - thresholds: The styles of the text references of the module,
  ///     such as `$percentage`, in order. They do not change `$gauge`, so
  ///     with the format `$gauge` the two presets look the same (a
  ///     question to the user is open, card ^c2fv6z5).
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
