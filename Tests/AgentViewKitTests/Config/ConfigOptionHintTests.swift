import AgentViewKitTestSupport
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The description of a config option is the accessibility hint of its
/// field, and the field shows no tooltip (the user, 2026-12-10: "no help
/// text in the UI"; card ^zs51pw4).
///
/// Each test lays out a field over a preview session in a window that is
/// never ordered in (``ControlProbe``), and reads the AX help of the field.
/// SwiftUI puts the text of a tooltip there too, so a field with no AX help
/// shows no tooltip.
@MainActor @Suite struct ConfigOptionHintTests {
  /// The description of the options of the tests.
  static let description = "How long the model thinks before it answers."

  /// The thought level option of ``ConfigOptionCommandsTests``, with
  /// ``description`` when `described` is `true`.
  ///
  /// - Parameter described: Whether the option has a description.
  /// - Returns: The option.
  static func thoughtOption(described: Bool) -> SessionConfigOption {
    var option = ConfigOptionCommandsTests.thoughtOption()
    option.description = described ? description : nil
    return option
  }

  /// The field of the menu of the config options for the thought level
  /// option.
  ///
  /// - Parameter described: Whether the option has a description.
  /// - Returns: The field.
  static func menuControl(described: Bool) -> ConfigOptionControl {
    let option = thoughtOption(described: described)
    return ConfigOptionControl(option: option, session: SessionModel.preview(configOptions: [option]))
  }

  /// The identifier of the field of the menu for the thought level option.
  static let menuControlIdentifier = ConfigOptionsView.controlIdentifier(for: ConfigOptionCommandsTests.thoughtID)

  /// A production change that fails this test: the field of the menu has
  /// the name of its option and the description as its tooltip, so its hint
  /// repeats its label.
  @Test func theDescriptionOfAnOptionIsTheHintOfItsMenuField() async throws {
    let hint = try #require(
      await ControlProbe.hint(of: Self.menuControlIdentifier, in: Self.menuControl(described: true)))

    #expect(hint == Self.description)
  }

  /// A production change that fails this test: the field of the menu of an
  /// option with no description has the name of the option as its tooltip.
  @Test func theMenuFieldOfAnOptionWithNoDescriptionHasNoHint() async throws {
    let hint = try #require(
      await ControlProbe.hint(of: Self.menuControlIdentifier, in: Self.menuControl(described: false)))

    #expect(hint == nil)
  }

  /// A production change that fails this test: the field of a category of
  /// an accessory row has the name of its option and the description as its
  /// tooltip, so its hint repeats its label.
  @Test func theDescriptionOfAnOptionIsTheHintOfItsCategoryField() async throws {
    let session = SessionModel.preview(configOptions: [Self.thoughtOption(described: true)])

    let hint = try #require(
      await ControlProbe.hint(of: ThoughtLevelPicker.pickerIdentifier, in: ThoughtLevelPicker(session: session)))

    #expect(hint == Self.description)
  }
}
