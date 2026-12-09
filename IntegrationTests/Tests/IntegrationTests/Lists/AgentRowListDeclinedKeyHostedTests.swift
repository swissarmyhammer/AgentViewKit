import AppKit
import EditorCommands
import EditorCommandsTestSupport
import EditorCommandsUI
import EditorTestSupport
import SwiftUI
import Testing

@testable import AgentViewKit

/// The window of one test: an ``AgentRowList`` of two rows that open, under
/// the key router of a host (`.commandKeyRouting()`) and a command system.
/// Two key handlers of the host record the keys: one around the list, inside
/// the router, and one around the router, at the root of the window. A key
/// that the router does not use goes on to the handler around the router.
/// `HostedViewHarness.sendKey(_:modifiers:)` sends a key through the
/// application, which makes the window key.
@MainActor private struct DeclineBed {
  /// The ids of the rows, in list order.
  static let ids = ["first", "second"]

  /// The list of the bed.
  static let scope = AgentRowListScope(list: FocusSegment(kind: "declineList"), rowKind: "declineRow")

  /// The id of the command of the host that the test binds at a row and that
  /// declines each run.
  static let declinerID: CommandID = "host.declineOnRow"

  /// The command system of the window.
  let system: CommandSystem

  /// The id of each open, in order.
  let opened: ReportRecorder<String>

  /// The characters of each key that reaches the key handler of the host
  /// around the list, inside the router, in order.
  let hostKeys: ReportRecorder<String>

  /// The characters of each key that reaches the key handler of the host
  /// around the router, in order.
  let passedKeys: ReportRecorder<String>

  /// The runs of the declining command.
  let declines = CommandRunLog()

  /// The harness that shows the window.
  let harness: HostedViewHarness<AnyView>

  /// Mounts the list, waits for the beacons of its rows, and gives the focus
  /// to the second row.
  init() async throws {
    let system = CommandSystem()
    let opened = ReportRecorder<String>()
    let hostKeys = ReportRecorder<String>()
    let passedKeys = ReportRecorder<String>()
    let open = opened.report
    let reportKey = hostKeys.report
    let reportPassedKey = passedKeys.report
    self.system = system
    self.opened = opened
    self.hostKeys = hostKeys
    self.passedKeys = passedKeys
    let list = AgentRowList(Self.ids, id: \.self, scope: Self.scope) { id in
      open(id)
    } row: { id in
      Text(id)
    }
    .onKeyPress(phases: .down) { press in
      reportKey(press.characters)
      return .ignored
    }
    .commandKeyRouting()
    .onKeyPress(phases: .down) { press in
      reportPassedKey(press.characters)
      return .ignored
    }
    .commandSystem(system)
    harness = HostedViewHarness(AnyView(list), size: HostedViewHarness<AnyView>.defaultSize)
    await RunLoopBlockFence.afterPendingBlocks()
    try #require(await waitForLiveBeacons([Self.rowPath(0), Self.rowPath(1)], in: system))
    try #require(system.geometry.requestFocus(at: Self.rowPath(1)))
    harness.render()
  }

  /// The path of the scope of the row at `index`.
  ///
  /// - Parameter index: The index of the row.
  /// - Returns: The path of the row.
  static func rowPath(_ index: Int) -> FocusPath {
    scope.path(ofRow: ids[index])
  }

  /// Binds `chord` at the focused row to a command of the host that declines
  /// each run.
  ///
  /// - Parameter chord: The chord of the command.
  func bindDecliner(to chord: KeyChord) {
    system.registry.register(
      .makeRecording(id: Self.declinerID, keys: [.cua: chord], log: declines, handles: false),
      at: Self.rowPath(1))
  }
}

/// A key that a command declines at a row of an ``AgentRowList`` goes on
/// (EditorKit ^jaxzzkn, AVK ^zb5td6w).
///
/// The decision for the list: a declined key falls through. The Open command
/// of the list declines only where its availability is unavailable (no open
/// action, or a path off a row), and EditorKit checks that availability just
/// before the run, so the Open command takes each key it is offered. A key
/// that a command nearer the row declines goes on to the next binding, which
/// is the Open command for Return. A key that every command declines leaves
/// the key router of the window `.ignored`, so the key goes on to the host,
/// also past the router.
@Suite(.serialized, .hostedSerially) @MainActor struct AgentRowListDeclinedKeyHostedTests {
  @Test func returnThatACommandOfTheRowDeclinesOpensTheRow() async throws {
    let bed = try await DeclineBed()
    defer { bed.harness.close() }
    bed.bindDecliner(to: KeyChord.return)

    try bed.harness.sendKey(.return)

    #expect(bed.declines.runs.map(\.id) == [DeclineBed.declinerID])
    #expect(bed.opened.values == [DeclineBed.ids[1]])
  }

  @Test func aKeyThatEveryCommandDeclinesGoesOnToTheHost() async throws {
    let bed = try await DeclineBed()
    defer { bed.harness.close() }
    let key: KeyEquivalent = "x"
    bed.bindDecliner(to: KeyChord(String(key.character)))

    try bed.harness.sendKey(key)

    #expect(bed.declines.runs.map(\.id) == [DeclineBed.declinerID])
    #expect(bed.hostKeys.values == [String(key.character)])
    #expect(bed.passedKeys.values == [String(key.character)])
  }
}
