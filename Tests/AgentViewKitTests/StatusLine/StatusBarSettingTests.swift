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
  /// the status line, or loses the `minimal` preset that hides the text of
  /// the context item.
  @Test func theBarPresetsAreTheDefaultAndMinimal() {
    #expect(StatusBars.builtin.map(\.name) == ["default", "minimal"])
    #expect(StatusBars.defaultDefinition.name == "default")
  }

  /// A production change that fails this test: the bar presets change the
  /// status line presets.
  @Test func theStatusLinePresetsDoNotChange() {
    #expect(StatusLines.builtin.map(\.name) == ["default", "minimal", "full"])
  }

  /// A production change that fails this test: the default bar preset
  /// shows a module other than the use of the context window.
  @Test func defaultBarPresetShowsOnlyTheContextModule() {
    #expect(StatusBars.defaultDefinition.format.text == "$context")
  }

  /// A production change that fails this test: the default bar preset
  /// shows no context gauge or no percentage beside it, or the space and
  /// the percent sign show with no percentage.
  @Test func defaultBarPresetShowsTheGaugeAndThePercentage() {
    #expect(StatusBars.defaultDefinition.context.format.text == "$gauge( $percentage%)")
  }

  /// A production change that fails this test: the `minimal` bar preset
  /// shows text beside its gauge, or shows another module.
  @Test func minimalBarPresetShowsOnlyTheContextGauge() throws {
    let minimal = try #require(StatusBars.named("minimal"))

    #expect(minimal.format.text == "$context")
    #expect(minimal.context.format.text == "$gauge")
  }

  // MARK: - Resolve

  /// A production change that fails this test: a setting that names the
  /// `minimal` preset gets the default bar.
  @Test func presetSelectsTheMinimalBarPreset() {
    let resolution = StatusBarSetting.resolve(.object(["preset": .string("minimal")]))
    #expect(resolution.definition == StatusBars.named("minimal"))
    #expect(resolution.problems.isEmpty)
  }

  /// A production change that fails this test: with no `statusbar` key,
  /// the bar shows no context gauge, so the gauge is not on by default.
  @Test func noSettingShowsTheContextGauge() {
    let definition = StatusBarSetting.resolve(nil).definition
    #expect(definition.context.format.references.contains("gauge"))
  }

  /// A production change that fails this test: the preset name selects a
  /// preset of the status line.
  @Test func presetSelectsTheBuiltinBarPreset() {
    let resolution = StatusBarSetting.resolve(.object(["preset": .string("default")]))
    #expect(resolution.definition == StatusBars.defaultDefinition)
    #expect(resolution.problems.isEmpty)
  }

  /// The bar preset names that the bar does not know: a preset that only the
  /// status line has, and a name that no preset has.
  nonisolated static let unknownBarPresets = ["full", "fancy"]

  /// A production change that fails this test: a bar setting that names a
  /// preset that is not known shows an error to the person, or does not show
  /// the default bar (the user, 2026-12-08).
  @Test(arguments: unknownBarPresets) func anUnknownBarPresetGivesTheDefaultBarWithNoProblem(name: String) {
    let resolution = StatusBarSetting.resolve(.object(["preset": .string(name)]))
    #expect(resolution.definition == StatusBars.defaultDefinition)
    #expect(resolution.problems.isEmpty)
  }

  /// A production change that fails this test: a preset value that is not
  /// a name is no longer a problem of the bar.
  @Test func aBarPresetThatIsNotANameIsAProblem() {
    let resolution = StatusBarSetting.resolve(.object(["preset": .number(2)]))
    #expect(resolution.definition == StatusBars.defaultDefinition)
    #expect(resolution.problems.map(\.keyPath) == [["statusbar", "preset"]])
  }

  /// A production change that fails this test: the rule of the bar for an
  /// unknown preset name also applies to the status line, so a wrong
  /// `statusline` preset name shows no problem.
  @Test func anUnknownStatusLinePresetIsStillAProblem() {
    let resolution = StatusLineSetting.resolve(.object(["preset": .string("fancy")]))
    #expect(resolution.definition == StatusLines.defaultDefinition)
    #expect(resolution.problems.map(\.keyPath) == [["statusline", "preset"]])
  }

  /// A production change that fails this test: the format or the options of
  /// a module do not change the bar preset.
  @Test func goodKeysChangeTheBarPresetKeyByKey() {
    let value: JSONValue = .object([
      "preset": .string("default"),
      "format": .string("$model $context"),
      "context": .object(["format": .string("$used of $size")]),
    ])
    let resolution = StatusBarSetting.resolve(value)
    var expected = StatusBars.defaultDefinition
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
