import EditorCommands
import Testing

@testable import AgentViewKit

/// The context menu place of the value commands of the select config
/// options of a session (card ^2n371zc).
///
/// A host style can put each value command in the context menu, for
/// example in a submenu Reasoning Effort. The standard style puts no value
/// command in the context menu. Each test registers the commands of a
/// preview session in a registry with no window, with the fixture of
/// ``ConfigOptionCommandsTests``. No test shows a window or takes the focus.
@MainActor @Suite struct ConfigValueContextMenuTests {
  /// The context menu group of the host in the host style test.
  nonisolated static let hostGroup = 3

  /// The context menu submenu of the host in the host style test.
  nonisolated static let hostSubmenu = ContextMenuSubmenu(
    id: MenuSubmenuID("chat.effort"), title: "Reasoning Effort", group: hostGroup, order: 0)

  /// The context menu place of a command of the host style.
  ///
  /// - Parameter command: The value command.
  /// - Returns: The place in the submenu Reasoning Effort, in the order of
  ///   the values.
  nonisolated static func hostPlacement(of command: ConfigValueCommand) -> ContextMenuPlacement {
    ContextMenuPlacement(group: 0, order: Double(command.valueIndex), submenu: hostSubmenu)
  }

  /// The style of the host: the standard title and menu place, and the
  /// context menu place ``hostPlacement(of:)``.
  nonisolated static let hostStyle = ConfigValueCommandStyle { command in
    let standard = ConfigValueCommandPresentation.standard(for: command)
    return ConfigValueCommandPresentation(
      title: standard.title, menu: standard.menu, contextMenu: hostPlacement(of: command))
  }

  /// The context menu place of each registered value command of the
  /// thought level option, in the order of the values.
  ///
  /// - Parameter style: The style of the value commands.
  /// - Returns: The context menu places.
  static func contextMenus(with style: ConfigValueCommandStyle) throws -> [ContextMenuPlacement?] {
    var fixture = ConfigOptionCommandsTests.makeFixture()
    fixture.register(style: style)
    let commands = ConfigValueCommand.commands(for: [ConfigOptionCommandsTests.thoughtOption()])
    return try commands.map { try #require(fixture.registry.definition(for: $0.id, at: fixture.path)).contextMenu }
  }

  /// A production change that fails this test: the scope registers a value
  /// command with no context menu place, or with another place than the
  /// place of the host style.
  @Test func theStyleOfTheHostGivesTheContextMenuPlaceOfEachCommand() throws {
    let expected = ConfigValueCommand.commands(for: [ConfigOptionCommandsTests.thoughtOption()])
      .map(Self.hostPlacement(of:))

    #expect(try Self.contextMenus(with: Self.hostStyle) == expected)
  }

  /// A production change that fails this test: the standard style puts the
  /// value commands in the context menu.
  @Test func theStandardStyleGivesNoContextMenuPlace() throws {
    #expect(try Self.contextMenus(with: .standard).allSatisfy { $0 == nil })
  }
}
