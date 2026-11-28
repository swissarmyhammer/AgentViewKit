import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The value commands of the select config options of a session (TestudoApp
/// D218, card ^qa6mwba): one EditorKit command for each value, which sends
/// `session/set_config_option` and shows a checkmark on the current value.
///
/// The registry tests register the commands with
/// ``AgentCommandRegistration``, as the mount of a scope does, in a registry
/// with no window. The session is a preview model that the test changes with
/// `apply(_:)`, so each change is done when the call returns, and its request
/// sender records each request. The scope test lays out a scope in an
/// `NSHostingView` with no window. No test shows a window or takes the focus.
@MainActor @Suite struct ConfigOptionCommandsTests {
  /// The id of the thought level option.
  static let thoughtID = SessionConfigId(rawValue: "thought_level")

  /// The name of the thought level option.
  static let thoughtName = "Thought Level"

  /// The id and the name of each value of the thought level option, in the
  /// order of the agent.
  static let thoughtValues = [("low", "Low"), ("medium", "Medium"), ("high", "High")]

  /// The value that the agent reports as current, before a test changes it.
  static let currentValue = SessionConfigValueId(rawValue: "medium")

  /// The value that the run tests choose.
  static let chosenValue = SessionConfigValueId(rawValue: "high")

  /// The thought level option with three flat values.
  ///
  /// - Parameter current: The current value.
  /// - Returns: The option.
  static func thoughtOption(current: SessionConfigValueId = currentValue) -> SessionConfigOption {
    SessionConfigOption(
      configId: thoughtID, name: thoughtName, category: .thoughtLevel,
      type: .select(
        SessionConfigSelect(
          currentValue: current,
          options: .array(thoughtValues.map { .object(["value": .string($0.0), "name": .string($0.1)]) }))))
  }

  /// The update that reports `options` as the config options of the session.
  ///
  /// - Parameter options: The options.
  /// - Returns: The update.
  static func update(_ options: [SessionConfigOption]) -> SessionUpdate {
    .configOptionUpdate(ConfigOptionUpdate(configOptions: options))
  }

  /// The objects of one registration test.
  struct Fixture {
    /// The target of the scope.
    let target: AgentCommandTarget
    /// The session model of the scope.
    let model: SessionModel
    /// The sender that records each request of the model.
    let sender: PreviewSessionRequestSender
    /// The path of the scope.
    let path: FocusPath
    /// The registry of the scope.
    var registry = CommandRegistry()

    /// Registers the commands of the scope from the current options of the
    /// session, as the mount of the scope does after each update of the
    /// scope.
    ///
    /// - Parameters:
    ///   - style: The style of the value commands.
    ///   - groupsOff: The groups that the host turns off.
    mutating func register(
      style: ConfigValueCommandStyle = .standard, groupsOff: Set<AgentCommandGroup> = []
    ) {
      AgentCommandRegistration.register(
        target, at: path, into: &registry, groupsOff: groupsOff,
        configValues: ConfigValueCommand.commands(for: target.session?.configOptions ?? []),
        configValueStyle: style)
    }

    /// The rows of the value commands at the path of the scope, in the
    /// order of the values.
    var valueRows: [EligibleCommand] {
      ConfigOptionCommandsTests.valueRows(at: path, in: registry)
    }
  }

  /// Makes a fixture for a preview session with the thought level option,
  /// and registers its commands.
  ///
  /// - Returns: The fixture.
  static func makeFixture() -> Fixture {
    let sender = PreviewSessionRequestSender()
    let model = SessionModel.preview(configOptions: [thoughtOption()], requestSender: sender)
    let target = AgentCommandTarget()
    target.session = model
    var fixture = Fixture(
      target: target, model: model, sender: sender,
      path: FocusPath.root(AgentCommandTarget.segment(for: model)))
    fixture.register()
    return fixture
  }

  /// The rows of the value commands of `registry` at `path`, in the order of
  /// the command ids of the values of the thought level option.
  ///
  /// - Parameters:
  ///   - path: The path of the scope.
  ///   - registry: The registry.
  /// - Returns: The rows.
  static func valueRows(at path: FocusPath, in registry: CommandRegistry) -> [EligibleCommand] {
    let order = ConfigValueCommand.commands(for: [thoughtOption()]).map(\.id)
    let place = { (row: EligibleCommand) in order.firstIndex(of: row.id) ?? order.endIndex }
    return registry.eligible(path: path).filter { ConfigValueCommand.isValueCommandID($0.id) }
      .sorted { place($0) < place($1) }
  }

  /// The command id of the value `raw` of the thought level option.
  ///
  /// - Parameter raw: The raw id of the value.
  /// - Returns: The command id.
  static func commandID(of raw: SessionConfigValueId) throws -> CommandID {
    try #require(ConfigValueCommand.commands(for: [thoughtOption()]).first { $0.value == raw }).id
  }

  // MARK: - Commands

  /// A production change that fails this test: the scope registers no
  /// command for a value, or a title that does not name the option and the
  /// value.
  @Test func aSelectOfThreeValuesGivesOneCommandForEachValueWithTheOptionAndTheValueInTheTitle() {
    let fixture = Self.makeFixture()

    #expect(
      fixture.valueRows.map(\.title) == [
        "Session: Set Thought Level to Low", "Session: Set Thought Level to Medium",
        "Session: Set Thought Level to High",
      ])
  }

  /// A production change that fails this test: a run of a value command
  /// sends no request, or sends another option or value.
  @Test func aRunOfAValueCommandSendsSetConfigOptionWithThatOptionAndValue() async throws {
    let fixture = Self.makeFixture()

    try #require(fixture.registry.perform(try Self.commandID(of: Self.chosenValue), at: fixture.path))
    let sender = fixture.sender
    await ObservationWait.until { !sender.sent.isEmpty }

    #expect(
      sender.sent == [
        .setConfigOption(
          SetSessionConfigOptionRequest(
            configId: Self.thoughtID, sessionId: fixture.model.sessionId, value: .id(Self.chosenValue)))
      ])
  }

  /// A production change that fails this test: the registration keeps the
  /// commands of an option that the session no longer reports.
  @Test func anUpdateWithNoThoughtLevelOptionRemovesItsCommands() throws {
    var fixture = Self.makeFixture()
    try #require(fixture.valueRows.count == Self.thoughtValues.count)

    fixture.model.apply(Self.update([]))
    fixture.register()

    #expect(fixture.valueRows.isEmpty)
  }

  /// A production change that fails this test: a boolean option gives a
  /// value command.
  @Test func aBooleanOptionGivesNoCommand() {
    let web = SessionConfigOption(
      configId: SessionConfigId(rawValue: "web"), name: "Web Search",
      type: .boolean(SessionConfigBoolean(currentValue: true)))

    #expect(ConfigValueCommand.commands(for: [web]).isEmpty)
  }

  /// A production change that fails this test: two values whose raw ids
  /// differ only by the separator of the id parts get one command id.
  @Test func twoOptionsWhoseIdsJoinToTheSameTextGetTwoCommandIDs() {
    let first = SessionConfigOption(
      configId: SessionConfigId(rawValue: "a.b"), name: "A", category: nil,
      type: .select(
        SessionConfigSelect(
          currentValue: SessionConfigValueId(rawValue: "c"),
          options: .array([.object(["value": .string("c"), "name": .string("C")])]))))
    let second = SessionConfigOption(
      configId: SessionConfigId(rawValue: "a"), name: "A", category: nil,
      type: .select(
        SessionConfigSelect(
          currentValue: SessionConfigValueId(rawValue: "b.c"),
          options: .array([.object(["value": .string("b.c"), "name": .string("BC")])]))))

    #expect(Set(ConfigValueCommand.commands(for: [first, second]).map(\.id)).count == 2)
  }

  // MARK: - Choice

  /// A production change that fails this test: the commands are no choice,
  /// or the check state does not follow the current value.
  @Test func theCommandOfTheCurrentValueIsOnAndTheOthersAreOff() {
    let fixture = Self.makeFixture()

    #expect(fixture.valueRows.map(\.isOn) == [false, true, false])
  }

  /// A production change that fails this test: the check state of a value
  /// command says "on" for a toggle in place of "selected" for a choice.
  @Test func eachValueCommandIsAChoice() {
    let fixture = Self.makeFixture()

    #expect(fixture.valueRows.map(\.checkKind) == [.choice, .choice, .choice])
  }

  /// A production change that fails this test: the check state keeps the
  /// value of the registration, so an update that changes the current
  /// value does not move the checkmark.
  @Test func anUpdateThatChangesTheCurrentValueMovesTheCheckmark() {
    let fixture = Self.makeFixture()

    fixture.model.apply(Self.update([Self.thoughtOption(current: Self.chosenValue)]))

    #expect(fixture.valueRows.map(\.isOn) == [false, false, true])
  }

  // MARK: - Host style

  /// The menu of the host in the host style test.
  nonisolated static let hostMenu: MenuPath = "Model"

  /// The submenu of the host in the host style test.
  nonisolated static let hostSubmenu = MenuSubmenu(
    id: MenuSubmenuID("model.effort"), title: "Reasoning Effort", group: "effort", order: 0)

  /// The style of the host: the Model menu, the submenu Reasoning Effort,
  /// and the title "Model: Use the <Level> Effort".
  nonisolated static let hostStyle = ConfigValueCommandStyle { command in
    ConfigValueCommandPresentation(
      title: "Model: Use the \(command.valueName) Effort",
      menu: MenuPlacement(path: hostMenu, group: "effort", order: Double(command.valueIndex), submenu: hostSubmenu))
  }

  /// A production change that fails this test: the scope gives the
  /// standard title in place of the title of the host style.
  @Test func theStyleOfTheHostGivesTheTitleOfEachCommand() {
    var fixture = Self.makeFixture()

    fixture.register(style: Self.hostStyle)

    #expect(
      fixture.valueRows.map(\.title) == [
        "Model: Use the Low Effort", "Model: Use the Medium Effort", "Model: Use the High Effort",
      ])
  }

  /// A production change that fails this test: the scope gives the
  /// standard menu place in place of the menu place of the host style.
  @Test func theStyleOfTheHostGivesTheMenuPlaceOfEachCommand() throws {
    var fixture = Self.makeFixture()

    fixture.register(style: Self.hostStyle)

    let id = try Self.commandID(of: Self.chosenValue)
    let index = try #require(Self.thoughtValues.firstIndex { $0.0 == Self.chosenValue.rawValue })
    let definition = try #require(fixture.registry.definition(for: id, at: fixture.path))
    #expect(
      definition.menu
        == MenuPlacement(path: Self.hostMenu, group: "effort", order: Double(index), submenu: Self.hostSubmenu))
  }

  /// A production change that fails this test: the standard style puts the
  /// rows directly in the Session menu, with no submenu of the option.
  @Test func theStandardStylePutsTheValuesInASubmenuOfTheOptionInTheSessionMenu() throws {
    let fixture = Self.makeFixture()

    let id = try Self.commandID(of: Self.chosenValue)
    let definition = try #require(fixture.registry.definition(for: id, at: fixture.path))
    #expect(definition.menu?.path == .session)
    #expect(definition.menu?.submenu?.title == Self.thoughtName)
  }

  // MARK: - Groups and read-only sessions

  /// A production change that fails this test: the value commands are in no
  /// group that the host can turn off.
  @Test func aHostThatTurnsOffTheConfigGroupGetsNoValueCommand() throws {
    var fixture = Self.makeFixture()
    try #require(fixture.valueRows.count == Self.thoughtValues.count)

    fixture.register(groupsOff: [.config])

    #expect(fixture.valueRows.isEmpty)
  }

  /// A production change that fails this test: the scope of a read-only
  /// session registers value commands, which the session refuses.
  @Test func aReadOnlySessionHasNoValueCommand() throws {
    let model = ReadOnlyThreadTests.readOnlyModel()
    model.apply(Self.update([Self.thoughtOption()]))
    try #require(model.configOptions?.isEmpty == false)
    let target = AgentCommandTarget()
    target.session = model
    var fixture = Fixture(
      target: target, model: model, sender: PreviewSessionRequestSender(),
      path: FocusPath.root(AgentCommandTarget.segment(for: model)))

    fixture.register()

    #expect(fixture.valueRows.isEmpty)
  }

  /// A production change that fails this test: the teardown of a scope
  /// keeps its value commands in the registry.
  @Test func theTeardownOfTheScopeRemovesTheValueCommands() throws {
    var fixture = Self.makeFixture()
    try #require(fixture.valueRows.count == Self.thoughtValues.count)

    AgentCommandRegistration.deregister(at: fixture.path, from: &fixture.registry)

    #expect(fixture.valueRows.isEmpty)
  }

  // MARK: - The scope

  /// The size of the hosting view of the scope test, in points.
  static let hostSize = CGSize(width: 100, height: 100)

  /// A production change that fails this test: the body of the scope does
  /// not read the config options, so a `config_option_update` leaves the
  /// commands of the old options in the registry.
  @Test func theScopeRemovesTheCommandsOfAnOptionThatAnUpdateRemoves() throws {
    let model = SessionModel.preview(
      configOptions: [Self.thoughtOption()], requestSender: PreviewSessionRequestSender())
    let system = CommandSystem()
    let hosting = StyleViewHost.host(
      Color.clear.agentCommandScope(session: model).commandSystem(system), size: Self.hostSize)
    let path = FocusPath.root(AgentCommandTarget.segment(for: model))
    try #require(Self.valueRows(at: path, in: system.registry).count == Self.thoughtValues.count)

    model.apply(Self.update([]))
    StyleViewHost.layOut(hosting)

    #expect(Self.valueRows(at: path, in: system.registry).isEmpty)
  }
}
