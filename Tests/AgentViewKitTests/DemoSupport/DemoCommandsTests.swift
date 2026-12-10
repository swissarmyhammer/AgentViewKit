import EditorCommands
import Testing

@testable import AgentViewKitDemoSupport

/// The commands of the ACP tab of the demo app (cards ^y9b0k3f and
/// ^rzf0y6k): Stop Agent, Settings… and Close Settings.
///
/// Each test registers the commands in a registry with no view, and runs a
/// command by id or a key at the path of its scope.
@MainActor struct DemoCommandsTests {
  /// The path of the scope of the ACP tab.
  static let tab = FocusPath.root(DemoCommands.tabSegment)

  /// The path of the scope of the settings sheet.
  static let sheet = FocusPath.root(DemoCommands.settingsSheetSegment)

  /// A count of calls.
  final class Calls {
    /// The number of calls.
    var count = 0
  }

  /// A registry with the commands of the ACP tab at ``tab``.
  ///
  /// - Parameters:
  ///   - stops: Counts the runs of Stop Agent.
  ///   - shows: Counts the runs of Settings….
  /// - Returns: The registry, with the scope node that the `.commandScope`
  ///   of the tab gives in a view.
  static func tabRegistry(stops: Calls = Calls(), shows: Calls = Calls()) -> CommandRegistry {
    var registry = CommandRegistry()
    registry.tree = registry.tree.merging(nil, by: .scope, at: tab)
    registry.register(DemoCommands.stopAgent { stops.count += 1 }, at: tab)
    registry.register(DemoCommands.showSettings(isAvailable: { true }) { shows.count += 1 }, at: tab)
    return registry
  }

  /// A registry with the commands of the settings sheet at ``sheet``.
  ///
  /// - Parameter closes: Counts the runs of Close Settings.
  /// - Returns: The registry, with the scope node that the
  ///   `.commandScope` of the sheet gives in a view.
  static func sheetRegistry(closes: Calls) -> CommandRegistry {
    var registry = CommandRegistry()
    registry.tree = registry.tree.merging(nil, by: .scope, at: sheet)
    DemoCommands.registerSettingsSheet(at: sheet, into: &registry) { closes.count += 1 }
    return registry
  }

  @Test func stopAgentRunsTheStopOfTheTab() {
    let stops = Calls()
    let registry = Self.tabRegistry(stops: stops)

    _ = registry.perform(DemoCommands.stopAgentID, at: Self.tab)

    #expect(stops.count == 1)
  }

  @Test func settingsShowsTheSettingsSheet() {
    let shows = Calls()
    let registry = Self.tabRegistry(shows: shows)

    _ = registry.perform(DemoCommands.showSettingsID, at: Self.tab)

    #expect(shows.count == 1)
  }

  @Test func commandCommaIsSettings() {
    let registry = Self.tabRegistry()

    #expect(
      registry.resolveKey(DemoCommands.settingsKey.asSequence, mode: .cua, at: Self.tab)
        == .command(DemoCommands.showSettingsID, scope: Self.tab))
  }

  @Test func closeSettingsClosesTheSheet() {
    let closes = Calls()
    let registry = Self.sheetRegistry(closes: closes)

    _ = registry.perform(DemoCommands.closeSettingsID, at: Self.sheet)

    #expect(closes.count == 1)
  }

  @Test func returnIsTheDefaultActionOfTheSheet() {
    let registry = Self.sheetRegistry(closes: Calls())

    #expect(registry.resolveKey(StandardChords.submit.asSequence, mode: .cua, at: Self.sheet) == .role(.defaultAction, scope: Self.sheet))
  }

  @Test func theDefaultActionOfTheSheetIsCloseSettings() throws {
    let registry = Self.sheetRegistry(closes: Calls())

    let action = try #require(registry.availableRole(.defaultAction, from: Self.sheet))
    #expect(action.command.id == DemoCommands.closeSettingsID)
  }

  @Test(arguments: [StandardChords.leave, DemoCommands.closeKey])
  func aKeyOfTheSheetIsCloseSettings(_ chord: KeyChord) {
    let registry = Self.sheetRegistry(closes: Calls())

    #expect(
      registry.resolveKey(chord.asSequence, mode: .cua, at: Self.sheet)
        == .command(DemoCommands.closeSettingsID, scope: Self.sheet))
  }
}
