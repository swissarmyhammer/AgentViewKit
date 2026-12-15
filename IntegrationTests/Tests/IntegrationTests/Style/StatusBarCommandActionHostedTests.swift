import AgentViewKitStyle
import EditorCommands
import EditorCommandsTestSupport
import EditorCommandsUI
import EditorTestSupport
import SwiftUI
import Testing

/// Hosted tests of the command form of ``StatusBar/Action``: the bar draws it
/// as the button of a registered command, so the title, the availability and
/// the press come from the command and not from the action.
@Suite(.serialized, .hostedSerially) @MainActor struct StatusBarCommandActionHostedTests {
  /// The size of the window of the tests.
  static let windowSize = CGSize(width: 520, height: 160)

  /// The command of the tests.
  static let command: CommandID = "snapshot.reload"

  /// The title that the registered command gives its button.
  static let commandTitle = "Reload Snapshot"

  /// The accessibility identifier of the button of the tests.
  static let identifier = "command-reload"

  /// The segment of the scope above the bar.
  static let root = FocusSegment(kind: "statusBarCommandTests")

  /// The reason that an unavailable command gives.
  static let reason = "The snapshot is already loading."

  /// Mounts a bar whose button is the command form, under a command system
  /// that holds the command.
  ///
  /// - Parameters:
  ///   - log: The log that gets each run of the command.
  ///   - isAvailable: Whether the registered command is available.
  /// - Returns: The harness, which the test closes.
  static func mount(log: CommandRunLog, isAvailable: Bool = true) -> HostedViewHarness<some View> {
    let system = CommandSystem()
    let id = command
    let title = commandTitle
    let reason = reason
    system.registry.register(
      CommandDefinition(id: id, title: .static(title)) { _ -> any Command in
        if isAvailable { return RunRecordingCommand(id: id, log: log) }
        return UnavailableCommand(id: id, title: title, reason: reason)
      },
      at: .root(root))
    let harness = HostedViewHarness(size: windowSize) {
      StatusBar(
        message: StatusBarTests.message(.failure),
        action: StatusBar.Action(command: id, identifier: identifier)
      )
      .commandScope(segment: root)
      .commandSystem(system)
    }
    harness.render()
    return harness
  }

  @Test func theButtonShowsTheTitleOfTheCommand() throws {
    let harness = Self.mount(log: CommandRunLog())
    defer { harness.close() }

    let button = try #require(harness.element(identifier: Self.identifier))

    #expect(button.label == Self.commandTitle)
  }

  @Test func aPressRunsTheCommand() throws {
    let log = CommandRunLog()
    let harness = Self.mount(log: log)
    defer { harness.close() }

    try harness.perform(.press, on: Self.identifier)

    #expect(log.runs.map(\.id) == [Self.command])
  }

  @Test func theButtonIsOffWhenTheCommandIsNotAvailable() throws {
    let harness = Self.mount(log: CommandRunLog(), isAvailable: false)
    defer { harness.close() }

    let button = try #require(harness.element(identifier: Self.identifier))

    #expect(!button.isEnabled)
  }

  @Test func aPressOfAnUnavailableCommandRunsNothing() throws {
    let log = CommandRunLog()
    let harness = Self.mount(log: log, isAvailable: false)
    defer { harness.close() }

    _ = try? harness.perform(.press, on: Self.identifier)

    #expect(log.runs.isEmpty)
  }
}
