import AppKit
import EditorCommands
import EditorCommandsUI
import EditorSwiftUI
import EditorTestSupport
import SwiftUI
import Testing

@testable import AgentViewKitDemoSupport

/// Hosted tests of the commands of the ACP tab of the demo app and of its
/// settings sheet, through the key router of the window and through their
/// buttons (cards ^y9b0k3f and ^rzf0y6k).
///
/// Each test shows the button of a command in the scope that the tab or the
/// sheet makes (`acpTabCommands`, `settingsSheetCommands`), lands the focus
/// on the button, and sends a key or presses the button.
@Suite(.serialized, .hostedSerially) @MainActor struct DemoCommandKeysHostedTests {
  /// The accessibility identifier of the button of each test.
  static let buttonIdentifier = "demo-command-button"

  /// The calls of a command.
  final class Calls {
    /// The number of calls.
    var count = 0
  }

  /// Shows the button of `command` in `content`, under `system`, and lands
  /// the focus on the button. `content` gives the key router of the window.
  ///
  /// - Parameters:
  ///   - command: The command of the button.
  ///   - scope: The segment of the scope that `content` makes.
  ///   - system: The command system of the window.
  ///   - content: Puts the button in the scope and adds the commands.
  /// - Returns: The harness.
  /// - Throws: An issue when EditorKit does not land the focus on the button.
  static func mount(
    _ command: CommandID, in scope: FocusSegment, system: CommandSystem,
    _ content: (AnyView) -> some View
  ) async throws -> HostedViewHarness<some View> {
    let button = AnyView(EditorButton(command: command).accessibilityIdentifier(buttonIdentifier))
    let harness = HostedViewHarness(size: HostedViewHarness<AnyView>.defaultSize) {
      content(button)
        .commandSystem(system)
        .transaction { $0.disablesAnimations = true }
    }
    harness.render()
    let path = FocusPath.root(scope).appending(.editorButton(command: command))
    try #require(await waitForLiveBeacons([path], in: system))
    try #require(system.geometry.requestFocus(at: path))
    harness.render()
    return harness
  }

  /// Mounts the button of Close Settings in the scope of the settings sheet.
  ///
  /// - Parameter closes: Counts the runs of Close Settings.
  /// - Returns: The harness.
  /// - Throws: An issue when EditorKit does not land the focus.
  static func mountSheet(closes: Calls) async throws -> HostedViewHarness<some View> {
    try await mount(DemoCommands.closeSettingsID, in: DemoCommands.settingsSheetSegment, system: CommandSystem()) {
      $0.settingsSheetCommands { closes.count += 1 }
    }
  }

  /// Mounts the button of `command` in the scope of the ACP tab.
  ///
  /// - Parameters:
  ///   - command: The command of the button.
  ///   - stops: Counts the runs of Stop Agent.
  ///   - shows: Counts the runs of Settings….
  /// - Returns: The harness.
  /// - Throws: An issue when EditorKit does not land the focus.
  static func mountTab(
    _ command: CommandID, stops: Calls = Calls(), shows: Calls = Calls()
  ) async throws -> HostedViewHarness<some View> {
    try await mount(command, in: DemoCommands.tabSegment, system: CommandSystem()) {
      $0.acpTabCommands(stopAgent: { stops.count += 1 }, canShowSettings: { true }) { shows.count += 1 }
        .commandKeyRouting()
    }
  }

  // MARK: - The settings sheet

  @Test func returnClosesTheSettingsSheet() async throws {
    let closes = Calls()
    let harness = try await Self.mountSheet(closes: closes)
    defer { harness.close() }

    try harness.sendKey(.return)

    #expect(closes.count == 1)
  }

  @Test func escapeClosesTheSettingsSheet() async throws {
    let closes = Calls()
    let harness = try await Self.mountSheet(closes: closes)
    defer { harness.close() }

    try harness.sendKey(.escape)

    #expect(closes.count == 1)
  }

  @Test func commandWClosesTheSettingsSheet() async throws {
    let closes = Calls()
    let harness = try await Self.mountSheet(closes: closes)
    defer { harness.close() }

    try harness.sendKey("w", modifiers: .command)

    #expect(closes.count == 1)
  }

  @Test func theDoneButtonRunsCloseSettings() async throws {
    let closes = Calls()
    let harness = try await Self.mountSheet(closes: closes)
    defer { harness.close() }

    try harness.perform(.press, on: Self.buttonIdentifier)

    #expect(closes.count == 1)
  }

  // MARK: - The ACP tab

  @Test func commandCommaShowsTheSettings() async throws {
    let shows = Calls()
    let harness = try await Self.mountTab(DemoCommands.showSettingsID, shows: shows)
    defer { harness.close() }

    try harness.sendKey(",", modifiers: .command)

    #expect(shows.count == 1)
  }

  @Test func theStopAgentButtonRunsStopAgent() async throws {
    let stops = Calls()
    let harness = try await Self.mountTab(DemoCommands.stopAgentID, stops: stops)
    defer { harness.close() }

    try harness.perform(.press, on: Self.buttonIdentifier)

    #expect(stops.count == 1)
  }
}
