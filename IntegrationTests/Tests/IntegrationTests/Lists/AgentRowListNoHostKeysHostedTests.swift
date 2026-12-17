import AppKit
import EditorCommands
import EditorCommandsUI
import EditorTestSupport
import SwiftUI
import Testing

@testable import AgentViewKit

/// The focused path that a row of the list reads, which a test waits on.
@MainActor @Observable private final class RowPathProbe {
  /// The focused path of the window, or `nil` while no scope holds the focus.
  var path: FocusPath?
}

/// The content of a row that gives the command system of its environment to
/// the test: the system that the list uses.
private struct SystemProbe: View {
  /// The id of the row.
  let id: String

  /// Takes the system of the environment.
  let report: (CommandSystem?) -> Void

  /// Gets the focused path that the row reads below the system of the list.
  let probe: RowPathProbe

  @Environment(\.commandSystem) private var system
  @FocusedCommandPath private var focusedPath

  var body: some View {
    Text(id)
      .onAppear { report(system) }
      .onChange(of: focusedPath, initial: true) { _, path in probe.path = path }
  }
}

/// The window of one test: an ``AgentRowList`` of two rows that open, with no
/// command system and no key router (`.commandKeyRouting()`) of a host above
/// it. The list uses a command system of its own.
@MainActor private struct NoHostBed {
  /// The ids of the rows, in list order.
  static let ids = ["first", "second"]

  /// The list of the bed.
  static let scope = AgentRowListScope(list: FocusSegment(kind: "noHostList"), rowKind: "noHostRow")

  /// The id of each open, in order.
  let opened: ReportRecorder<String>

  /// The focused path that a row of the list reads (`@FocusedCommandPath`).
  let pathProbe: RowPathProbe

  /// The command system that the list uses, which the rows give.
  let system: CommandSystem

  /// The harness that shows the window.
  let harness: HostedViewHarness<AnyView>

  /// Mounts the list, waits until a row gives the own system of the list
  /// (a bounded wait), waits for the beacons of its rows, and gives the focus
  /// to the second row.
  ///
  /// - Parameter trigger: What opens a row with the mouse. The default is a
  ///   double click.
  /// - Throws: An issue when no row gives the system, or when a beacon is not
  ///   live in time.
  init(trigger: AgentRowOpenTrigger = .doubleClick) async throws {
    let opened = ReportRecorder<String>()
    let systems = ReportRecorder<CommandSystem?>()
    let open = opened.report
    let report = systems.report
    let probe = RowPathProbe()
    pathProbe = probe
    self.opened = opened
    harness = HostedViewHarness(
      AnyView(
        AgentRowList(Self.ids, id: \.self, scope: Self.scope, openOn: trigger) { id in
          open(id)
        } row: { id in
          SystemProbe(id: id, report: { report($0) }, probe: probe)
        }),
      size: HostedViewHarness<AnyView>.defaultSize)
    await harness.renderAfter { !systems.values.isEmpty }
    let system = try #require(systems.values.first ?? nil)
    self.system = system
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

  /// The row that holds the first responder of the window.
  ///
  /// - Returns: The path of the row, or `nil` when no row holds it.
  func focusedRow() -> FocusPath? {
    guard let responder = harness.window.firstResponder as? NSView,
      let frame = WindowSpace.rect(of: responder)
    else { return nil }
    return [Self.rowPath(0), Self.rowPath(1)].first { system.geometry.rect(of: $0) == frame }
  }
}

/// The keys of an ``AgentRowList`` need the command system and the key
/// router of the host at the root of the window. The list reads no key
/// itself, so with neither of them a key does nothing, and the list does not
/// stop the app.
@Suite(.serialized, .hostedSerially) @MainActor struct AgentRowListNoHostKeysHostedTests {
  /// A production change that fails this test: the list reads its keys
  /// itself again, so Return opens the row with no key router in the window.
  @Test func returnOpensNoRowWithNoHostSystemAndNoRouter() async throws {
    let bed = try await NoHostBed()
    defer { bed.harness.close() }
    try #require(bed.focusedRow() == NoHostBed.rowPath(1))

    try bed.harness.sendKey(.return)

    #expect(bed.opened.values.isEmpty)
  }

  /// A production change that fails this test: a row of a list that opens
  /// on a click is a focusable view with the activate interaction of
  /// SwiftUI (`.focusable(interactions: .activate)`), so Space opens the
  /// row outside the keymap, with no key router in the window (card
  /// ^rzf0y6k).
  @Test(arguments: [AgentRowOpenTrigger.click, .doubleClick])
  func spaceOpensNoRowWithNoHostSystemAndNoRouter(_ trigger: AgentRowOpenTrigger) async throws {
    let bed = try await NoHostBed(trigger: trigger)
    defer { bed.harness.close() }
    try #require(bed.focusedRow() == NoHostBed.rowPath(1))

    try bed.harness.sendKey(.space)

    #expect(bed.opened.values.isEmpty)
  }

  /// A production change that fails this test: the list reads its keys
  /// itself again, so the Up Arrow selects the row before with no key router
  /// in the window.
  @Test func theUpArrowMovesNoSelectionWithNoHostSystemAndNoRouter() async throws {
    let bed = try await NoHostBed()
    defer { bed.harness.close() }
    try #require(bed.focusedRow() == NoHostBed.rowPath(1))

    try bed.harness.sendKey(.upArrow)

    #expect(bed.focusedRow() == NoHostBed.rowPath(1))
  }

  /// The own system of the list still holds the commands of the list: the
  /// open command runs at the focused row when the test performs Return in
  /// the registry. Thus the key does nothing only because no router reads
  /// the system.
  @Test func theOwnSystemOfTheListStillHoldsTheOpenCommand() async throws {
    let bed = try await NoHostBed()
    defer { bed.harness.close() }

    _ = bed.system.registry.performKey(KeyChord.return.asSequence, at: NoHostBed.rowPath(1))

    #expect(bed.opened.values == [NoHostBed.ids[1]])
  }

  /// The path of the focused scope of the window reads below the own command
  /// system of a list that has no host system above it: a row of the list reads
  /// the path of the focused row, and not `nil`. A production change that fails
  /// this test: the list reads the focused path in a place that no registry of
  /// its own system keeps (`@FocusedCommandPath` above `.commandSystem(_:)`),
  /// where the read is `nil`.
  @Test func aRowReadsTheFocusedPathBelowTheOwnSystemOfTheList() async throws {
    let bed = try await NoHostBed(trigger: .click)
    defer { bed.harness.close() }
    try #require(bed.focusedRow() == NoHostBed.rowPath(1))

    await bed.harness.renderAfter { bed.pathProbe.path == NoHostBed.rowPath(1) }

    #expect(
      bed.pathProbe.path == NoHostBed.rowPath(1),
      "the path that a row reads: \(String(describing: bed.pathProbe.path))")
  }
}
