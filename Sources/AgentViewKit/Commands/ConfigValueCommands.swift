import EditorCommands
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI

/// One value of a select config option of a session, as an EditorKit
/// command (TestudoApp D218, D108).
///
/// The scope of a thread (``SwiftUI/View/agentCommandScope(session:)``)
/// registers one command for each value of each select option that the
/// session reports in `SessionModel.configOptions`, such as "Session: Set
/// Thought Level to High". A run sends `session/set_config_option` with the
/// id of the option and the id of the value. The command is a choice: its
/// row shows a checkmark while its value is the current value of the option.
///
/// The commands follow the options. A `config_option_update` that adds an
/// option or a value adds its commands, and one that removes an option or a
/// value removes them. An option that the session does not report gives no
/// command. A host gives the title, the menu place and the context menu
/// place of each command with ``SwiftUI/View/configValueCommandStyle(_:)``.
public nonisolated struct ConfigValueCommand: Sendable, Hashable {
  /// The start of the command id of each value command.
  static let idPrefix = AgentCommandVerb.idPrefix + "configValue."

  /// The text between the id of the option and the id of the value in a
  /// command id.
  private static let idSeparator = "."

  /// The characters that a part of a command id keeps as written. Each
  /// other character, the separator too, is percent-encoded, so that two
  /// values never have one command id.
  private static let idCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))

  /// The id of the option.
  public let optionId: SessionConfigId

  /// The name of the option, as the agent gives it.
  public let optionName: String

  /// The category of the option, or `nil` when the agent gives none.
  public let category: SessionConfigOptionCategory?

  /// The id of the value.
  public let value: SessionConfigValueId

  /// The name of the value, as the agent gives it.
  public let valueName: String

  /// The place of the option among the select options of the session,
  /// from zero.
  public let optionIndex: Int

  /// The place of the value among the values of its option, from zero. For
  /// grouped values, the values of each group follow the values of the
  /// group before it.
  public let valueIndex: Int

  /// The command id of the value, `agent.configValue.<option>.<value>`, with
  /// each part percent-encoded.
  public var id: CommandID {
    CommandID(Self.idPrefix + Self.idPart(optionId.rawValue) + Self.idSeparator + Self.idPart(value.rawValue))
  }

  /// One value command for each value of each select option of `options`.
  ///
  /// A select option whose values the kit cannot read gives no command. A
  /// boolean option and an option of a type that the kit does not know give
  /// no command.
  ///
  /// - Parameter options: The config options of the session, in the order of
  ///   the agent.
  /// - Returns: The commands, option by option, in the order of the values.
  public static func commands(for options: [SessionConfigOption]) -> [ConfigValueCommand] {
    let selects = options.compactMap { option -> (option: SessionConfigOption, values: [SessionConfigSelectOption])? in
      guard case .select(let select) = option.type, let choices = select.choices else { return nil }
      return (option, choices.options)
    }
    return selects.enumerated().flatMap { optionIndex, select in
      select.values.enumerated().map { valueIndex, value in
        ConfigValueCommand(
          optionId: select.option.configId, optionName: select.option.name, category: select.option.category,
          value: value.value, valueName: value.name, optionIndex: optionIndex, valueIndex: valueIndex)
      }
    }
  }

  /// Tells if `id` is the command id of a value command.
  ///
  /// - Parameter id: The command id.
  /// - Returns: `true` when the id starts with the prefix of the value
  ///   commands.
  static func isValueCommandID(_ id: CommandID) -> Bool {
    id.rawValue.hasPrefix(idPrefix)
  }

  /// One part of a command id: `raw`, with each character that is not a
  /// letter, a digit, `-` or `_` percent-encoded.
  ///
  /// - Parameter raw: The raw id of an option or of a value.
  /// - Returns: The part.
  private static func idPart(_ raw: String) -> String {
    raw.addingPercentEncoding(withAllowedCharacters: idCharacters) ?? raw
  }
}

/// The title, the menu place and the context menu place of a
/// ``ConfigValueCommand``.
public nonisolated struct ConfigValueCommandPresentation: Sendable, Equatable {
  /// The group of the Session menu that holds the submenus of the standard
  /// presentation.
  public static let menuGroup = "agentConfig"

  /// The title that the menus and the palette show, in the language of the
  /// user.
  public var title: String

  /// The place of the command in the menu bar, or `nil` for no menu. With a
  /// submenu, the row is in that submenu.
  public var menu: MenuPlacement?

  /// The place of the command in the context menu of the thread, or `nil`
  /// for no context menu. With a submenu (`ContextMenuPlacement.submenu`),
  /// the row is in that submenu.
  public var contextMenu: ContextMenuPlacement?

  /// Makes a presentation.
  ///
  /// - Parameters:
  ///   - title: The title that the menus and the palette show.
  ///   - menu: The place in the menu bar, or `nil` for no menu.
  ///   - contextMenu: The place in the context menu, or `nil` for no context
  ///     menu. The default is `nil`.
  public init(title: String, menu: MenuPlacement?, contextMenu: ContextMenuPlacement? = nil) {
    self.title = title
    self.menu = menu
    self.contextMenu = contextMenu
  }

  /// The presentation of the kit: the title "Session: Set <Option> to
  /// <Value>", in the Session menu, in one submenu for each option. The
  /// submenu has the name of the option, the submenus are in the order of
  /// the options, and the rows of a submenu are in the order of the values.
  /// The standard presentation puts no row in the context menu.
  ///
  /// - Parameter command: The value command.
  /// - Returns: The presentation.
  public static func standard(for command: ConfigValueCommand) -> ConfigValueCommandPresentation {
    let submenu = MenuSubmenu(
      id: MenuSubmenuID(menuGroup + "." + command.optionId.rawValue), title: command.optionName,
      group: menuGroup, order: Double(command.optionIndex))
    return ConfigValueCommandPresentation(
      title: String(localized: "Session: Set \(command.optionName) to \(command.valueName)", bundle: .module),
      menu: MenuPlacement(path: .session, group: menuGroup, order: Double(command.valueIndex), submenu: submenu))
  }
}

/// How the value commands of a scope show: the title, the menu place and the
/// context menu place of each ``ConfigValueCommand``.
///
/// A host gives its own style with
/// ``SwiftUI/View/configValueCommandStyle(_:)``. For example, TestudoApp puts
/// the values of the `thought_level` option in its Model menu, in the
/// submenu Reasoning Effort, as "Model: Use the High Effort", and also in a
/// submenu Reasoning Effort of the context menu of the chat. It keeps the
/// standard presentation for the other options.
public nonisolated struct ConfigValueCommandStyle: Sendable {
  /// The style of the kit: ``ConfigValueCommandPresentation/standard(for:)``
  /// for each command.
  public static let standard = ConfigValueCommandStyle(ConfigValueCommandPresentation.standard(for:))

  /// Gives the presentation of one command.
  private let present: @Sendable (ConfigValueCommand) -> ConfigValueCommandPresentation

  /// Makes a style.
  ///
  /// - Parameter present: Gives the presentation of one command. It runs
  ///   each time the scope registers its commands.
  public init(_ present: @escaping @Sendable (ConfigValueCommand) -> ConfigValueCommandPresentation) {
    self.present = present
  }

  /// The presentation of `command` in this style.
  ///
  /// - Parameter command: The value command.
  /// - Returns: The presentation.
  public func presentation(of command: ConfigValueCommand) -> ConfigValueCommandPresentation {
    present(command)
  }
}

// MARK: - Command

/// The EditorKit command of one ``ConfigValueCommand``: it sets the option
/// of the session of its target to the value.
///
/// The command is a value, as EditorKit requires. It holds its target
/// weakly, so a registry that outlives the thread does not keep the thread.
/// A command with no target is unavailable.
nonisolated struct SetConfigValueCommand: EditorCommands.Command {
  /// The value that the command sets.
  let value: ConfigValueCommand

  /// The title of the command, from the style of the scope.
  let title: String

  /// The target that the command acts on.
  weak let target: AgentCommandTarget?

  /// The command id of the value.
  var id: CommandID { value.id }

  /// Tells if the command can run: while the target has a session.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: The availability at the target.
  func availability(in context: CommandContext) -> Availability {
    CommandTargetAccess.availability(at: target, unavailable: .threadNotShown) { $0.availability(of: value) }
  }

  /// Sends `session/set_config_option` with the option and the value. With
  /// no target, the run declines.
  ///
  /// - Parameter context: The context of the invocation.
  /// - Returns: `true` when the request started.
  func run(in context: CommandContext) -> Bool {
    CommandTargetAccess.run(at: target) { $0.run(value) }
  }

  /// The EditorKit definition of `value` for `target`.
  ///
  /// The definition is a choice (`CommandCheckKind.choice`): its check
  /// state is on while `value` is the current value of its option, so the
  /// menu shows a checkmark on that row, and a `config_option_update` that
  /// changes the current value moves the checkmark.
  ///
  /// - Parameters:
  ///   - value: The value command.
  ///   - style: The style that gives the title, the menu place and the
  ///     context menu place.
  ///   - target: The target that the command acts on.
  /// - Returns: The definition.
  static func definition(
    of value: ConfigValueCommand, style: ConfigValueCommandStyle, for target: AgentCommandTarget
  ) -> CommandDefinition {
    let presentation = style.presentation(of: value)
    return CommandDefinition(
      id: value.id, title: .static(presentation.title), menu: presentation.menu,
      contextMenu: presentation.contextMenu,
      isOn: { [weak target] _ in CommandTargetAccess.read(at: target, absent: false) { $0.isCurrent(value) } },
      checkKind: .choice,
      make: { [weak target] _ in SetConfigValueCommand(value: value, title: presentation.title, target: target) })
  }
}

// MARK: - Target

extension AgentCommandTarget {
  /// Tells if the scope registers the value commands of its session.
  ///
  /// A read-only session (`SessionModel.isReadOnly`, TestudoApp D208 (i))
  /// refuses a change, so the scope registers no value command for it, as
  /// for each other group that changes the session
  /// (``AgentCommandGroup/changesSession``).
  var registersConfigValues: Bool {
    session?.isReadOnly != true
  }

  /// The availability of the command of `value`: available while the
  /// target has a session.
  ///
  /// - Parameter value: The value command.
  /// - Returns: The availability.
  func availability(of value: ConfigValueCommand) -> Availability {
    session == nil ? .threadNotShown : .available
  }

  /// Sends `session/set_config_option` with the option and the value of
  /// `value`, with ``requestStartReport``.
  ///
  /// - Parameter value: The value command.
  /// - Returns: `true` when the request started, `false` with no session.
  func run(_ value: ConfigValueCommand) -> Bool {
    guard let session else { return false }
    session.startSetConfigOption(value.optionId, to: .id(value.value), reporting: requestStartReport)
    return true
  }

  /// Tells if the value of `value` is the current value of its option in
  /// the session.
  ///
  /// - Parameter value: The value command.
  /// - Returns: `true` when the session reports the value as current.
  func isCurrent(_ value: ConfigValueCommand) -> Bool {
    ConfigOptionFields.value(of: value.optionId, in: session?.configOptions ?? []) == value.value
  }
}

// MARK: - Environment

extension EnvironmentValues {
  /// The style of the value commands of the scopes in this view. The value
  /// is ``ConfigValueCommandStyle/standard`` until a view sets it with
  /// ``SwiftUI/View/configValueCommandStyle(_:)``.
  @Entry var configValueCommandStyle: ConfigValueCommandStyle = .standard
}

extension View {
  /// Gives the title, the menu place and the context menu place of each
  /// value command of the agent command scopes in this view (TestudoApp
  /// D218).
  ///
  /// Each scope registers one ``ConfigValueCommand`` for each value of each
  /// select option of its session. Apply the modifier outside the scope. A
  /// change of the style takes effect at the next update of the scope.
  ///
  /// ```swift
  /// AgentThreadView(session: session)
  ///   .configValueCommandStyle(ConfigValueCommandStyle { command in
  ///     guard command.category == .thoughtLevel else { return .standard(for: command) }
  ///     let order = Double(command.valueIndex)
  ///     let effort = MenuSubmenu(id: "model.effort", title: "Reasoning Effort", group: "effort", order: 0)
  ///     let chatEffort = ContextMenuSubmenu(id: "chat.effort", title: "Reasoning Effort", group: 3, order: 0)
  ///     return ConfigValueCommandPresentation(
  ///       title: "Model: Use the \(command.valueName) Effort",
  ///       menu: MenuPlacement(path: "Model", group: "effort", order: order, submenu: effort),
  ///       contextMenu: ContextMenuPlacement(group: 0, order: order, submenu: chatEffort))
  ///   })
  /// ```
  ///
  /// - Parameter style: The style of the value commands.
  /// - Returns: A view that gives `style` to the scopes in it.
  public func configValueCommandStyle(_ style: ConfigValueCommandStyle) -> some View {
    environment(\.configValueCommandStyle, style)
  }
}
