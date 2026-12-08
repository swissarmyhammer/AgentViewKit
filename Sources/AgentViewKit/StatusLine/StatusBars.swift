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
  /// The context format of the bar: the gauge of the context window that
  /// the session uses. The gauge of the bar shows the percentage in its
  /// center (``SwiftUI/EnvironmentValues/statusLineGaugeShowsValue``), so
  /// the format has no `$percentage` (the user, 2026-12-02).
  static let gaugeFormat: StatusLineFormat = "$gauge"

  /// The builtin presets: `default` only. The gauge always shows the
  /// percentage in its center, so the bar has no `minimal` preset (the
  /// user, 2026-12-08, Testudo D228 (c)). A `statusbar` setting that names
  /// another preset, such as `minimal`, gets the default preset with no
  /// problem (``unknownPresetIsDefault``).
  public static let builtin: [StatusLineDefinition] = [defaultBar]

  /// A bar preset name that is not known selects the default preset, with
  /// no problem. Thus a setting that names the old `minimal` preset shows
  /// the default bar, and the person sees no error.
  public static let unknownPresetIsDefault = true

  /// The default bar: only the `context` module, with the format `$gauge`.
  private static var defaultBar: StatusLineDefinition {
    var definition = StatusLineDefinition(
      name: StatusLines.defaultName,
      description:
        "The gauge of the context window that the session uses, with the percentage in its center. Its arc is a "
        + "gradient of the theme color of the gauge, the style color of the module.",
      format: "$context")
    definition.context.format = gaugeFormat
    return definition
  }
}
