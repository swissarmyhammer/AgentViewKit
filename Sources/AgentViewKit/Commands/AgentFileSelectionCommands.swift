import EditorCommands
import EditorCommandsUI
import Foundation

/// The selection commands of a file view, Add to Selection and Extend
/// Selection, as EditorKit commands (card ^se9sxxe).
///
/// Each click is a chord of the keymap: the definition of each command binds
/// its CUA click chord (``clickChord``), and the CUA layer is under the Vim
/// and the Emacs layers, so the click applies in each mode, and a user
/// rebinds it as a key. A file view (``InspectorSelectable``) puts EditorKit's
/// `.commandClick(command:)` of each command on itself. EditorKit
/// takes a bound click in the window before any gesture sees it, and of two
/// bindings that catch one click the outer one wins, so a host row around the
/// file that binds the same clicks would take them from a tap gesture of the
/// file. The file view keeps the bound clicks of each binding around it from
/// its place (`.blocksCommandClicks()`), and its own bindings still catch
/// them, so the click changes the file selection and runs no command of the
/// row.
///
/// The scope of the file (``AgentAttachmentScope``) registers the commands at
/// its own path, with the select action of the view on its target, only when
/// the view selects its file. The commands have no place in a menu: the view
/// names each one as an accessibility action of its own.
nonisolated enum AgentFileSelectionVerb: String, CaseIterable, Sendable {
  /// Adds the file to the selection, or takes it out: a Command-click.
  case addFileToSelection

  /// Extends the selection to the file, in transcript order: a Shift-click.
  case extendFileSelection

  /// The command id of the verb, `agent.<verb>`.
  var id: CommandID {
    CommandID(AgentCommandVerb.idPrefix + rawValue)
  }

  /// The kind of the press that the verb makes.
  var change: AttachmentSelectionChange {
    switch self {
    case .addFileToSelection: .toggle
    case .extendFileSelection: .extend
    }
  }

  /// The title of the verb: the name of the accessibility action of its
  /// press.
  var title: String {
    change.actionName
  }

  /// The CUA click chord of the verb: the click that runs it by default. A
  /// Command-click adds, and a Shift-click extends.
  var clickChord: KeyChord {
    switch self {
    case .addFileToSelection: StandardChords.toggleSelectionClick
    case .extendFileSelection: StandardChords.extendSelectionClick
    }
  }

  /// The EditorKit definition of the verb for `target`, whose keymap binds
  /// the click chord of the verb (``clickChord``).
  ///
  /// The chord is in the definition only, not in the ``action``: the key of
  /// an action also makes the command unavailable while a text input in its
  /// scope has the focus (``AgentAttachmentCommand``), and a click is not a
  /// key that a text input takes.
  ///
  /// - Parameter target: The target of the scope.
  /// - Returns: The definition.
  func definition(for target: AgentAttachmentTarget) -> CommandDefinition {
    let action = action
    var presentation = action.presentation
    presentation.key = clickChord
    return CommandDefinition(presentation, target: target) { target, _ in
      AgentAttachmentCommand(action: action, target: target)
    }
  }

  /// The command action of the verb: it runs the select action of the
  /// target with the change of the verb, and it has no place in a menu. With
  /// no select action, the command is unavailable and its run declines.
  var action: AgentAttachmentCommand.Action {
    AgentAttachmentCommand.Action(
      id: id, title: title,
      availability: { target, _ in target.select == nil ? .attachmentNotShown : .available },
      run: { [change] target, _ in
        guard let select = target.select else { return false }
        select(change)
        return true
      })
  }
}
