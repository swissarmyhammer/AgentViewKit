import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The `thought_level` config option of a session as an EditorKit
/// `ChoiceField` in the menu style, for an accessory row of a host
/// (TestudoApp D218). ``DefaultPromptAccessory`` does not show it: the kit
/// puts the reasoning effort in the menus and the context menu.
///
/// The view reads `SessionModel.configOptions` in its body, and shows the
/// first select option of the `thought_level` category, with one menu item
/// for each value. Grouped values stand in one menu section for each group.
/// Each value is also a named accessibility action of the field, the name of
/// the value. When the model has no such option, or `configOptions` is `nil`
/// or empty, the view is empty.
///
/// A change calls `SessionModel.setConfigOption(_:)` with an `id` value. The
/// field shows the value of the model only: the new value shows when the
/// agent reports it in a later `config_option_update`. The value commands of
/// the thread scope (``ConfigValueCommand``) set the same option from the
/// menus, the palette and the keys.
public struct ThoughtLevelPicker: View {
  /// The accessibility identifier of the field.
  public static let pickerIdentifier = "thought-level-picker"

  /// The session model whose thought level option the view shows.
  let session: SessionModel

  /// Makes the view.
  ///
  /// - Parameter session: The session model whose thought level option the
  ///   view shows.
  public init(session: SessionModel) {
    self.session = session
  }

  /// The option that the view shows.
  ///
  /// - Parameter options: The config options of the session.
  /// - Returns: The first select option of the `thought_level` category, or
  ///   `nil`.
  public static func thoughtLevelOption(in options: [SessionConfigOption]) -> SessionConfigOption? {
    ConfigOptionFields.firstSelect(of: .thoughtLevel, in: options)
  }

  /// The menu of the thought level option, or nothing when the session
  /// reports no select option of the `thought_level` category.
  public var body: some View {
    ConfigCategoryChoice(
      session: session, category: .thoughtLevel, identifier: Self.pickerIdentifier, pickerStyle: .menu,
      showsGroups: true)
  }
}

#Preview("Thought level") {
  ThoughtLevelPicker(session: PreviewFixtures.configuredSession)
}
