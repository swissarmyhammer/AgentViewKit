import EditorSwiftUI
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// The first select config option of one category of a session as an
/// EditorKit `ChoiceField`, for a control of an accessory row.
///
/// ``PermissionModePicker`` shows the `mode` category and
/// ``ThoughtLevelPicker`` shows the `thought_level` category with this view.
/// The view reads `SessionModel.configOptions` in its body. When the session
/// has no select option of the category, or its values do not read, the view
/// is empty. Each value is a named accessibility action of the field, the
/// name of the value. The description of the option is the accessibility
/// hint of the field.
///
/// A change calls `SessionModel.setConfigOption(_:)` with an `id` value. The
/// field shows the value of the model only, and keeps no copy of the
/// selected value: the new value shows when the agent reports it in a later
/// `config_option_update`. A failed call adds an error entry to the
/// transcript.
struct ConfigCategoryChoice<Style: PickerStyle>: View {
  /// The session model whose option the view shows.
  let session: SessionModel

  /// The category of the option.
  let category: SessionConfigOptionCategory

  /// The accessibility identifier of the field, also the id of its control
  /// scope.
  let identifier: String

  /// The picker style of the field.
  let pickerStyle: Style

  /// Whether the field puts grouped values in one section for each group.
  /// With `false`, the field ignores the groups.
  let showsGroups: Bool

  /// The choice field of the option, or nothing when the session reports no
  /// select option of ``category``.
  var body: some View {
    if let option = ConfigOptionFields.firstSelect(of: category, in: session.configOptions ?? []),
      case .select(let select) = option.type,
      let choices = select.choices
    {
      let selection = session.makeConfigBinding(
        for: option.configId, current: select.currentValue, send: SetSessionConfigOptionRequest.Value.id)
      ChoiceField(
        option.name, selection: selection,
        options: showsGroups ? choices.choiceOptions : choices.options.map { $0.choiceOption() }
      )
      .pickerStyle(pickerStyle)
      .accessibilityHint(ifAny: ConfigOptionFields.hint(of: option))
      .accessibilityIdentifier(identifier)
      .agentControlScope(identifier)
    }
  }
}
