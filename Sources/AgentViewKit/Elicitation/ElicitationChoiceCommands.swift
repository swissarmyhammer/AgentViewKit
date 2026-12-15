import AgentViewKitStyle
import EditorCommands
import EditorCommandsUI
import SwiftUI

// The commands of the radio group of a single-choice field, and then the keys
// that the keymap binds to them (user rule: each key that is not a typed
// character goes key → keymap → command; TestudoApp decisions D137 (d) and
// D255 (c)).
//
// The radio group is a command scope of its own in the scope of the card:
// `agentElicitationChoices:<field name>`. A landing on it, such as a jump or a
// nav move, focuses the group. The commands of the group:
//
// - Select Next Choice (`agent.selectNextChoice`) selects the option after
//   the selected option, or the first option when no option is selected. At
//   the last option it is not available, so the key goes on to the next
//   binding, such as a nav move out of the group.
// - Select Previous Choice (`agent.selectPreviousChoice`) selects the option
//   before the selected option, or the last option when no option is
//   selected. At the first option it is not available.
//
// The keymap binds Down Arrow to Select Next Choice and Up Arrow to Select
// Previous Choice (`StandardChords.nextKeys` and `previousKeys`: also `j` and
// `k` in Vim, and Control-N and Control-P in Emacs). A click on an option
// selects it.
//
// Press (`control.press`) is the Press command of the group, with the keys of
// `StandardChords.pressKeys` (EditorKit: "Space or Return presses the focused
// control"). The focus of a radio group is on its selected option, so a press
// keeps it; a group with no selected option selects its first option, as the
// first press of an AppKit radio group does.

extension CommandID {
  /// `agent.selectNextChoice`: Select Next Choice. Selects the option after
  /// the selected option of the radio group that has the focus.
  static let selectNextChoice = CommandID(AgentCommandVerb.idPrefix + "selectNextChoice")

  /// `agent.selectPreviousChoice`: Select Previous Choice. Selects the option
  /// before the selected option of the radio group that has the focus.
  static let selectPreviousChoice = CommandID(AgentCommandVerb.idPrefix + "selectPreviousChoice")
}

nonisolated extension AgentScopeKind {
  /// The kind of the scope of the radio group of a single-choice field of an
  /// elicitation form.
  static let elicitationChoices = "agentElicitationChoices"

  /// The segment of the scope of the radio group of a single-choice field.
  ///
  /// - Parameter name: The property name of the field.
  /// - Returns: The segment `agentElicitationChoices:<name>`.
  static func elicitationChoices(_ name: String) -> FocusSegment {
    FocusSegment(kind: elicitationChoices, id: name)
  }
}

/// The live values of the radio group of one single-choice field: the values
/// of its options in order, and the binding of the answer. The mount of the
/// group keeps them current, and the commands of the group read them.
@MainActor
final class ElicitationChoiceTarget {
  /// The title of the field, which the palette shows in the title of Press.
  var title = ""

  /// The values of the options, in the order of the group.
  var values: [String] = []

  /// The answer of the field.
  var answer: Binding<String?> = .constant(nil)

  /// The value of the option `step` places after the selected option.
  ///
  /// With no selected option, a step forward gives the first option and a
  /// step back gives the last option.
  ///
  /// - Parameter step: `1` for the next option, `-1` for the previous option.
  /// - Returns: The value, or `nil` when the step goes past an end of the
  ///   group, or when the group has no option.
  func value(steppingBy step: Int) -> String? {
    guard let selected = answer.wrappedValue, let index = values.firstIndex(of: selected) else {
      return step > 0 ? values.first : values.last
    }
    let next = index + step
    return values.indices.contains(next) ? values[next] : nil
  }

  /// Whether a press of the group has an option to press: the group has an
  /// option.
  var canPress: Bool { !values.isEmpty }

  /// Presses the group: with no selected option, it selects the first
  /// option. A group with a selected option keeps it.
  func press() {
    guard answer.wrappedValue == nil, let first = values.first else { return }
    answer.wrappedValue = first
  }

  /// Selects the option `step` places after the selected option.
  ///
  /// - Parameter step: `1` for the next option, `-1` for the previous option.
  /// - Returns: `true` when an option was selected.
  func select(steppingBy step: Int) -> Bool {
    guard let value = value(steppingBy: step) else { return false }
    answer.wrappedValue = value
    return true
  }
}

/// Select Next Choice or Select Previous Choice of one radio group.
///
/// `Command.run(in:)` is a `nonisolated` requirement, so the run goes to the
/// main actor through `MainActor.assumeIsolated`.
nonisolated private struct ElicitationChoiceStepCommand: EditorCommands.Command {
  /// The title of Select Next Choice.
  static var nextTitle: String { String(localized: "Select Next Choice", bundle: .module) }

  /// The title of Select Previous Choice.
  static var previousTitle: String { String(localized: "Select Previous Choice", bundle: .module) }

  /// The command id.
  let id: CommandID

  /// The title of the command.
  let title: String

  /// `1` for the next option, `-1` for the previous option.
  let step: Int

  /// The target of the group that registered the command.
  weak let target: ElicitationChoiceTarget?

  /// Available while the step selects an option of the group.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: The availability.
  func availability(in context: CommandContext) -> Availability {
    let canStep = MainActor.assumeIsolated { target?.value(steppingBy: step) != nil }
    guard canStep else { return step > 0 ? .noNextChoice : .noPreviousChoice }
    return .available
  }

  /// Selects the option of the step.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: `true` when an option was selected.
  func run(in context: CommandContext) -> Bool {
    MainActor.assumeIsolated { target?.select(steppingBy: step) ?? false }
  }

  /// The definition of one step command of `target`.
  ///
  /// - Parameters:
  ///   - id: The command id.
  ///   - title: The title of the command.
  ///   - step: `1` for the next option, `-1` for the previous option.
  ///   - keys: The key of the command in each keymap mode.
  ///   - target: The target of the group.
  /// - Returns: The definition.
  static func definition(
    _ id: CommandID, title: String, step: Int, keys: [KeymapMode: KeyChord], target: ElicitationChoiceTarget
  ) -> CommandDefinition {
    CommandDefinition(
      id: id, title: .static(title), keys: keys,
      make: { [weak target] _ in
        ElicitationChoiceStepCommand(id: id, title: title, step: step, target: target)
      })
  }
}

nonisolated extension Availability {
  /// The availability of Select Next Choice at the last option.
  static var noNextChoice: Availability {
    .unavailable(reason: String(localized: "The last option is selected.", bundle: .module))
  }

  /// The availability of Select Previous Choice at the first option.
  static var noPreviousChoice: Availability {
    .unavailable(reason: String(localized: "The first option is selected.", bundle: .module))
  }
}

/// Registers and removes the commands of one radio group at the path of its
/// scope.
enum ElicitationChoiceRegistration {
  /// The ids of the commands of a radio group.
  static let commandIDs: [CommandID] = [.selectNextChoice, .selectPreviousChoice, .press]

  /// Registers Select Next Choice, Select Previous Choice and Press at
  /// `path`.
  ///
  /// - Parameters:
  ///   - target: The target of the group.
  ///   - path: The path of the scope of the group.
  ///   - registry: The registry to register into.
  static func register(_ target: ElicitationChoiceTarget, at path: FocusPath, into registry: inout CommandRegistry) {
    registry.register(
      ElicitationChoiceStepCommand.definition(
        .selectNextChoice, title: ElicitationChoiceStepCommand.nextTitle, step: 1, keys: StandardChords.nextKeys,
        target: target),
      at: path)
    registry.register(
      ElicitationChoiceStepCommand.definition(
        .selectPreviousChoice, title: ElicitationChoiceStepCommand.previousTitle, step: -1,
        keys: StandardChords.previousKeys, target: target),
      at: path)
    registry.bindPress(
      .press(.press(target.title), isActive: { [weak target] in target?.canPress ?? false }) { [weak target] in
        target?.press()
      }, at: path)
  }

  /// Removes the commands that ``register(_:at:into:)`` wrote at `path`.
  ///
  /// - Parameters:
  ///   - path: The path of the scope of the group.
  ///   - registry: The registry to remove the commands from.
  static func deregister(at path: FocusPath, from registry: inout CommandRegistry) {
    for id in commandIDs {
      registry.unregister(id, at: path)
    }
  }
}

/// The scope of the radio group of a single-choice field, with its commands.
///
/// The modifier adds the segment `agentElicitationChoices:<name>` to the path
/// of the enclosing scope, and registers the commands of the group at that
/// path. With no command system or no enclosing scope, the group has no
/// scope and no command, and a click still selects an option.
private struct ElicitationChoiceScope: ViewModifier {
  /// The property name of the field.
  let name: String

  /// The title of the field.
  let title: String

  /// The values of the options, in order.
  let values: [String]

  /// The answer of the field.
  let answer: Binding<String?>

  /// The command system of the window, or `nil`.
  @Environment(\.commandSystem) private var system

  /// The path of the enclosing scope, or `nil` at the root.
  @Environment(\.commandScopePath) private var parentPath

  /// The target of the group.
  @State private var target = ElicitationChoiceTarget()

  func body(content: Content) -> some View {
    if let system, let parentPath {
      let segment = AgentScopeKind.elicitationChoices(name)
      content
        .background(
          AgentScopeAnchor(
            target: target, system: system, path: parentPath.appending(segment),
            unregister: ElicitationChoiceRegistration.deregister(at:from:),
            write: { [title, values, answer] target, _ in
              target.title = title
              target.values = values
              target.answer = answer
            },
            register: ElicitationChoiceRegistration.register(_:at:into:)))
        .commandScope(segment: segment)
    } else {
      content
    }
  }
}

extension View {
  /// Puts the radio group of a single-choice field in a command scope of
  /// its own, with Select Next Choice (Down Arrow) and Select Previous
  /// Choice (Up Arrow), and Press (Space).
  ///
  /// - Parameters:
  ///   - name: The property name of the field.
  ///   - title: The title of the field, for the title of Press.
  ///   - values: The values of the options, in order.
  ///   - answer: The answer of the field.
  /// - Returns: The group in its scope.
  func elicitationChoiceCommands(
    name: String, title: String, values: [String], answer: Binding<String?>
  ) -> some View {
    modifier(ElicitationChoiceScope(name: name, title: title, values: values, answer: answer))
  }
}
