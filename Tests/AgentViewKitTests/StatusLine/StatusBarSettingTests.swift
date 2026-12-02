@testable import AgentViewKit
import FoundationModelsACP
import Testing

/// The presets and the decode of the `statusbar` setting: the status bar of
/// the composer (Testudo ^1c29x01, D228). The setting has the model and the
/// rules of the `statusline` setting, with presets of its own. The shared
/// tests of the two settings (the presets code with no loss, no setting,
/// a wrong value) are in ``StatusLineSettingTests``.
@Suite struct StatusBarSettingTests {
  // MARK: - Presets

  /// A production change that fails this test: the bar has the presets of
  /// the status line, or no `minimal` preset.
  @Test func builtinBarPresetsAreDefaultAndMinimal() {
    #expect(StatusBars.builtin.map(\.name) == ["default", "minimal"])
  }

  /// A production change that fails this test: the default bar preset
  /// shows a module other than the use of the context window.
  @Test func defaultBarPresetShowsOnlyTheContextModule() {
    #expect(StatusBars.defaultDefinition.format.text == "$context")
  }

  /// A production change that fails this test: the default bar preset
  /// shows no context gauge, or it shows the percentage beside the gauge
  /// that shows it in its center (the user, 2026-12-02).
  @Test func defaultBarPresetShowsTheContextGauge() {
    #expect(StatusBars.defaultDefinition.context.format.text == "$gauge")
  }

  /// A production change that fails this test: the `minimal` bar preset
  /// shows more than the context gauge.
  @Test func minimalBarPresetShowsOnlyTheContextGauge() throws {
    let preset = try #require(StatusBars.named("minimal"))
    #expect(preset.context.format.text == "$gauge")
  }

  // MARK: - Resolve

  /// A production change that fails this test: with no `statusbar` key,
  /// the bar shows no context gauge, so the gauge is not on by default.
  @Test func noSettingShowsTheContextGauge() {
    let definition = StatusBarSetting.resolve(nil).definition
    #expect(definition.context.format.references.contains("gauge"))
  }

  /// A production change that fails this test: the preset name selects a
  /// preset of the status line.
  @Test func presetSelectsTheBuiltinBarPreset() {
    let resolution = StatusBarSetting.resolve(.object(["preset": .string("minimal")]))
    #expect(resolution.definition == StatusBars.named("minimal"))
    #expect(resolution.problems.isEmpty)
  }

  /// A production change that fails this test: the bar accepts the name of
  /// a preset that only the status line has.
  @Test func presetOfTheStatusLineOnlyIsAProblemAndKeepsTheDefaultBar() {
    let resolution = StatusBarSetting.resolve(.object(["preset": .string("full")]))
    #expect(resolution.definition == StatusBars.defaultDefinition)
    #expect(resolution.problems.map(\.keyPath) == [["statusbar", "preset"]])
  }

  /// A production change that fails this test: the format or the options of
  /// a module do not change the bar preset.
  @Test func goodKeysChangeTheBarPresetKeyByKey() throws {
    let value: JSONValue = .object([
      "preset": .string("minimal"),
      "format": .string("$model $context"),
      "context": .object(["format": .string("$used of $size")]),
    ])
    let resolution = StatusBarSetting.resolve(value)
    var expected = try #require(StatusBars.named("minimal"))
    expected.format = "$model $context"
    expected.context.format = "$used of $size"
    #expect(resolution.definition == expected)
    #expect(resolution.problems.isEmpty)
  }

  /// A production change that fails this test: an unknown key of the bar
  /// has no problem, or its key path is below `statusline`.
  @Test func unknownKeyIsAProblemWithTheBarKeyPath() {
    let resolution = StatusBarSetting.resolve(.object(["colour": .string("red")]))
    #expect(resolution.problems.map(\.keyPath) == [["statusbar", "colour"]])
    #expect(resolution.definition == StatusBars.defaultDefinition)
  }

  /// A production change that fails this test: a bar setting that is not
  /// an object changes the bar, or has no problem at the bar key.
  @Test func barSettingThatIsNotAnObjectIsAProblem() {
    let resolution = StatusBarSetting.resolve(.string("minimal"))
    #expect(resolution.definition == StatusBars.defaultDefinition)
    #expect(resolution.problems.map(\.keyPath) == [["statusbar"]])
  }

  /// A production change that fails this test: the decode of the bar
  /// changes the decode of the status line.
  @Test func statusLineSettingStillUsesTheStatusLinePresets() {
    let resolution = StatusLineSetting.resolve(.object(["preset": .string("full")]))
    #expect(resolution.definition == StatusLines.named("full"))
    #expect(resolution.problems.isEmpty)
  }
}
