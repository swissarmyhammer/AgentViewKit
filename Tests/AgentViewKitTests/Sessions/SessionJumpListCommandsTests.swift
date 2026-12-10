import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The commands of the Jump to Session list at its own scope, run with no
/// key (cards ^a5z7k8t and ^rzf0y6k).
///
/// Each test lays out a ``SessionJumpList`` in an `NSHostingView` with no
/// window, under a command system of the test, and keeps the hosting view
/// while it reads the registry. The list registers Go to Session
/// (`agent.jumpToSession`), its default action, and Close Jump List
/// (`edit.cancel`) at its scope. The hosted tests of the keys are in
/// `SessionJumpListKeysHostedTests`.
@MainActor struct SessionJumpListCommandsTests {
  /// The sessions that a list chose, and the number of its closes.
  @MainActor final class Record {
    /// The ids of the chosen sessions, in order.
    var chosen: [SessionId] = []

    /// The number of runs of the close action of the host.
    var closes = 0
  }

  /// A jump list of the sessions of ``SessionJumpListFixtures``, laid out
  /// with no window.
  struct Fixture {
    /// The scripted session of the tree.
    let session: ScriptedSession

    /// The entries of the list, in list order.
    let entries: [SessionPathEntry]

    /// The command system of the list.
    let system: CommandSystem

    /// The record of the actions of the host.
    let record: Record

    /// The hosting view, which keeps the list mounted.
    let hosting: NSView

    /// The path of the scope of the list.
    var path: FocusPath { .root(SessionJumpList.segment) }

    /// The path of the editor scope of the filter field.
    var fieldPath: FocusPath {
      path.appending(FocusSegment(kind: "editor", id: SessionJumpList.fieldIdentifier))
    }

    /// Opens the scripted tree, and lays out its jump list.
    ///
    /// - Parameter closes: Whether the host gives a close action.
    /// - Returns: The fixture. The caller closes ``session``.
    static func make(closes: Bool = true) async throws -> Fixture {
      let session = try await SessionJumpListFixtures.openSession()
      let entries = session.model.jumpEntries
      let system = CommandSystem()
      let record = Record()
      let hosting = NSHostingView(
        rootView: SessionJumpList(
          agent: SessionJumpListFixtures.agent, entries: entries,
          close: closes ? { record.closes += 1 } : nil
        ) { record.chosen.append($0) }
        .commandSystem(system))
      StyleViewHost.layOut(hosting)
      return Fixture(session: session, entries: entries, system: system, record: record, hosting: hosting)
    }

    /// Runs the command `id` at the scope of the list.
    ///
    /// - Parameters:
    ///   - id: The id of the command.
    ///   - payload: The payload of the run, or `nil`.
    /// - Returns: `true` when the command ran.
    func perform(_ id: CommandID, payload: CommandPayload? = nil) -> Bool {
      withExtendedLifetime(hosting) { system.registry.perform(id, at: path, payload: payload) }
    }
  }

  /// The id of Go to Session. It is not isolated to the main actor, because
  /// the factory of a command definition reads it.
  nonisolated static let goToSession = AgentCommandVerb.jumpToSession.id

  // MARK: - Go to Session

  /// A production change that fails this test: Go to Session with no
  /// payload shows no session, or a session that is not the first shown row.
  @Test func goToSessionWithNoPayloadShowsTheFirstShownSession() async throws {
    let fixture = try await Fixture.make()
    defer { fixture.session.close() }

    #expect(fixture.perform(Self.goToSession))

    #expect(fixture.record.chosen == [fixture.entries[0].sessionId])
  }

  /// A production change that fails this test: Go to Session reads no
  /// session from its payload, as a row runs it.
  @Test func goToSessionWithTheSessionOfARowShowsThatSession() async throws {
    let fixture = try await Fixture.make()
    defer { fixture.session.close() }
    let last = try #require(fixture.entries.last).sessionId

    #expect(fixture.perform(Self.goToSession, payload: AgentCommandPayload.session(last)))

    #expect(fixture.record.chosen == [last])
  }

  /// A production change that fails this test: Go to Session shows a
  /// session that the list does not hold.
  @Test func goToSessionWithASessionThatTheListDoesNotHoldRunsNothing() async throws {
    let fixture = try await Fixture.make()
    defer { fixture.session.close() }

    let ran = fixture.perform(Self.goToSession, payload: AgentCommandPayload.session(SessionId(rawValue: "none")))

    #expect(!ran)
    #expect(fixture.record.chosen.isEmpty)
  }

  /// A production change that fails this test: an empty list makes Go to
  /// Session available, so Return in the filter field leaves the field.
  @Test func goToSessionInAnEmptyListIsUnavailable() {
    let system = CommandSystem()
    let hosting = NSHostingView(
      rootView: SessionJumpList(agent: nil, entries: [], close: nil) { _ in }.commandSystem(system))
    StyleViewHost.layOut(hosting)

    let row = withExtendedLifetime(hosting) {
      system.registry.row(of: Self.goToSession, at: .root(SessionJumpList.segment))
    }

    #expect(row?.isEnabled == false)
  }

  /// A production change that fails this test: the default action of the
  /// list (Return) is not Go to Session, or has another title.
  @Test func goToSessionIsTheDefaultActionOfTheList() async throws {
    let fixture = try await Fixture.make()
    defer { fixture.session.close() }

    let answer = withExtendedLifetime(fixture.hosting) {
      fixture.system.registry.availableRole(.defaultAction, from: fixture.fieldPath)
    }

    #expect(answer?.command.id == Self.goToSession)
    #expect(answer?.command.title == "Go to Session")
  }

  /// A production change that fails this test: the default action does not
  /// take Return from the filter field (`takesReturnInFields`), so Return
  /// in the field only commits the text.
  @Test func goToSessionTakesReturnFromTheFilterField() async throws {
    let fixture = try await Fixture.make()
    defer { fixture.session.close() }

    let binding = withExtendedLifetime(fixture.hosting) {
      fixture.system.registry.roleBinding(for: .defaultAction, at: fixture.path)
    }

    #expect(binding?.takesYieldedKeys == true)
  }

  // MARK: - Close Jump List

  /// A production change that fails this test: Cancel at the scope of the
  /// list does not run the close action of the host.
  @Test func closeJumpListRunsTheCloseOfTheHost() async throws {
    let fixture = try await Fixture.make()
    defer { fixture.session.close() }

    #expect(fixture.perform(.cancel))

    #expect(fixture.record.closes == 1)
  }

  /// A production change that fails this test: Cancel of the list has the
  /// title of the standard Cancel, or no Esc.
  @Test func closeJumpListIsCancelWithItsTitleAndEsc() async throws {
    let fixture = try await Fixture.make()
    defer { fixture.session.close() }

    let (row, definition) = withExtendedLifetime(fixture.hosting) {
      (
        fixture.system.registry.row(of: .cancel, at: fixture.path),
        fixture.system.registry.definition(for: .cancel, at: fixture.path)
      )
    }

    #expect(row?.title == "Close Jump List")
    #expect(definition?.keys[.cua] == StandardChords.leave)
  }

  /// A production change that fails this test: with no close action of the
  /// host, Close Jump List takes Esc and does nothing.
  @Test func withNoCloseActionCloseJumpListIsUnavailable() async throws {
    let fixture = try await Fixture.make(closes: false)
    defer { fixture.session.close() }

    #expect(!fixture.perform(.cancel))
  }

  // MARK: - Drill out

  /// The id of the drill-out of EditorKit, which Cancel Edit of the filter
  /// field runs at the scope of the field.
  static let navDrillOutID: CommandID = "nav.drillOut"

  /// A production change that fails this test: the list registers no
  /// `nav.*` commands, so Cancel Edit of the filter field cannot drill out,
  /// the field keeps the focus, and a second Esc is Cancel Edit again in
  /// place of Close Jump List.
  @Test func cancelEditInTheFilterFieldHasADrillOut() async throws {
    let fixture = try await Fixture.make()
    defer { fixture.session.close() }

    let ran = withExtendedLifetime(fixture.hosting) {
      fixture.system.registry.perform(Self.navDrillOutID, at: fixture.fieldPath)
    }

    #expect(ran)
  }

  /// A production change that fails this test: the `nav.*` commands of the
  /// list take Esc at the scope of the list before Close Jump List.
  @Test func escapeAtTheListIsCloseJumpList() async throws {
    let fixture = try await Fixture.make()
    defer { fixture.session.close() }

    let resolution = withExtendedLifetime(fixture.hosting) {
      fixture.system.registry.resolveKey(StandardChords.leave.asSequence, mode: .cua, at: fixture.path)
    }

    #expect(resolution == .command(.cancel, scope: fixture.path))
  }

  /// A production change that fails this test: the `nav.*` commands of the
  /// list take Return at the scope of the list before Go to Session.
  @Test func returnAtTheListIsGoToSession() async throws {
    let fixture = try await Fixture.make()
    defer { fixture.session.close() }

    let resolution = withExtendedLifetime(fixture.hosting) {
      fixture.system.registry.resolveKey(KeyChord.return.asSequence, mode: .cua, at: fixture.path)
    }

    #expect(resolution == .role(.defaultAction, scope: fixture.path))
  }

  /// A production change that fails this test: the end of the registration
  /// of the list leaves its `nav.*` commands at the path of the list.
  @Test func theEndOfTheRegistrationRemovesTheDrillOut() {
    let system = CommandSystem()
    let target = SessionJumpListTarget()
    let path = FocusPath.root(SessionJumpList.segment)
    target.useNavigation(of: system)
    SessionJumpListCommands.register(target, at: path, into: &system.registry)

    SessionJumpListCommands.deregister(target, at: path, from: &system.registry)

    #expect(system.registry.definition(for: Self.navDrillOutID, at: path) == nil)
  }

  // MARK: - The row

  /// The payloads of the runs of a recorded command.
  @MainActor final class Payloads {
    /// The payloads, in order.
    var values: [CommandPayload?] = []
  }

  /// A command of the test that records the payload of each run.
  nonisolated struct RecordingCommand: EditorCommands.Command {
    /// The id of the command.
    let id: CommandID

    /// The payload of the run.
    let payload: CommandPayload?

    /// The record of the runs.
    let payloads: Payloads

    var title: String { "Recorded" }

    func availability(in context: CommandContext) -> Availability { .available }

    func run(in context: CommandContext) -> Bool {
      MainActor.assumeIsolated { payloads.values.append(payload) }
      return true
    }
  }

  /// The segment of the scope of the test around a row.
  static let rowHostSegment = FocusSegment(kind: "rowHost")

  /// A production change that fails this test: a press of a row runs a
  /// closure in place of Go to Session (`agent.jumpToSession`) with the
  /// session of the row.
  @Test func aPressOfARowRunsGoToSessionWithItsSession() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    try await session.announceChild(SessionJumpListFieldTests.child, title: SessionJumpListFieldTests.childTitle)
    let entry = try #require(session.model.jumpEntries.first)
    let system = CommandSystem()
    let payloads = Payloads()
    system.registry.register(
      CommandDefinition(id: Self.goToSession, title: .static("Recorded")) { payload in
        RecordingCommand(id: Self.goToSession, payload: payload, payloads: payloads)
      },
      at: .root(Self.rowHostSegment))
    let row = SessionJumpRow(entry: entry, agent: nil)
      .commandScope(segment: Self.rowHostSegment)
      .commandSystem(system)

    _ = await ControlProbe.read(SessionJumpList.rowIdentifier(for: entry.sessionId), in: row) {
      try? performAccessibilityPress(on: $0)
    }

    #expect(payloads.values.map { AgentCommandPayload.string(AgentCommandPayload.sessionKey, in: $0) } == [
      entry.sessionId.rawValue
    ])
  }
}
