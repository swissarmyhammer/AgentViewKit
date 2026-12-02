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
/// update, the gauge is empty and shows 0 in its center.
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
        "The gauge and the percentage of the context window that the session uses, with the color of its threshold.",
      format: gaugeFormat,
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
