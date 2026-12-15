import AgentViewKitDemoSupport
import AgentViewKitTestSupport
import AppKit
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import Observation
import SwiftUI
import Testing

@testable import AgentViewKit

/// The session picker and the thread close over a `ConnectionModel`
/// (plan.md §3.3, §3.8 "Session picker", "Capabilities", "Close").
///
/// Each test opens a ``ScriptedSession``. The view reads the session list,
/// the cursor flag and the capability flags of its connection model. The
/// tests assert on the frames that the scripted agent received.
///
/// The picker keeps the failure message of its calls in its own state, and
/// it reports the end of each call through
/// ``SwiftUI/EnvironmentValues/sessionListCallReport``. A test waits for that
/// report, with no clock, and then makes one render pass before it reads
/// the view.
@Suite(.serialized, .hostedSerially) @MainActor struct SessionPickerConnectionModelHostedTests {
  /// The size of a list that shows each row.
  static let listSize = CGSize(width: 480, height: 640)

  /// The cursor that the first page gives.
  static let secondPageCursor = "page-2"

  /// The id of the listed session that is not open.
  static let closedSessionID = "s2"

  /// The id of the session of the second page.
  static let secondPageSessionID = "s3"

  /// The working directory of the listed sessions.
  static let listedDirectory = "/work/app"

  /// The working directory of the session with no title.
  static let docsDirectory = "/work/docs"

  /// The title of the open session in the first page.
  static let openSessionTitle = "Fix the build"

  /// The title that a `session_info_update` gives to the open session.
  static let renamedTitle = "Ship the release"

  /// The `session/list` result of the first page: the open session and one
  /// session with no title, with a next cursor.
  static let firstPage = #"""
    {"sessions": [
       {"sessionId": "\#(ScriptedSession.sessionID)", "cwd": "\#(listedDirectory)",
        "title": "\#(openSessionTitle)"},
       {"sessionId": "\#(closedSessionID)", "cwd": "\#(docsDirectory)", "title": "   "}],
     "nextCursor": "\#(secondPageCursor)"}
    """#

  /// The `session/list` result of the second page: one session and no next
  /// cursor.
  static let secondPage = #"""
    {"sessions": [{"sessionId": "\#(secondPageSessionID)", "cwd": "\#(listedDirectory)",
                   "title": "Write the release notes"}]}
    """#

  /// The additional workspace roots of the listed session ``closedSessionID``
  /// in ``directoriesPage``.
  static let listedAdditionalDirectories = ["/work/shared", "/work/vendor"]

  /// A `session/list` result with one session that has additional workspace
  /// roots: ``closedSessionID`` in ``docsDirectory`` with
  /// ``listedAdditionalDirectories``.
  static let directoriesPage = #"""
    {"sessions": [{"sessionId": "\#(closedSessionID)", "cwd": "\#(docsDirectory)",
                   "additionalDirectories": ["\#(listedAdditionalDirectories.joined(separator: #"", ""#))"]}]}
    """#

  /// The `initialize` result of an agent that serves `session/delete`.
  static let deleteCapableInitialize = #"""
    {"info": {"name": "scripted-agent", "version": "1.0.0"}, "protocolVersion": 2,
     "capabilities": {"session": {"delete": {}}}}
    """#

  /// The `initialize` result of an agent with no session capability: it
  /// does not list, resume, close or delete sessions.
  static let sessionlessInitialize = #"""
    {"info": {"name": "scripted-agent", "version": "1.0.0"}, "protocolVersion": 2,
     "capabilities": {}}
    """#

  /// The `session/new` result of the session that ``ScriptedSession`` opens.
  static let scriptedNewSessionResult = #"{"sessionId": "\#(ScriptedSession.sessionID)"}"#

  /// The `session/new` result of a second session. A test sends that
  /// request after a step, and its answer comes after each frame of the
  /// step.
  static let fenceNewSessionResult = #"{"sessionId": "fence-session"}"#

  /// Tells whether the thread view of ``ClosingHost`` shows.
  @Observable final class Visibility {
    /// Whether the thread view shows.
    var showsThread = true
  }

  /// A host that removes its thread view when ``Visibility/showsThread`` is
  /// `false`.
  struct ClosingHost: View {
    /// The scripted session that the thread view shows.
    let session: ScriptedSession

    /// The flag that keeps the thread view.
    let visibility: Visibility

    var body: some View {
      if visibility.showsThread {
        AgentThreadView(session: session.model, connection: session.connection)
      }
    }
  }

  /// Opens a scripted session whose agent answers `session/list` with the
  /// two pages, in order.
  ///
  /// - Parameter initialize: The `initialize` result of the agent, or `nil`
  ///   for the default result of ``ScriptedSession``.
  /// - Returns: The open session.
  static func openSession(initialize: String? = nil) async throws -> ScriptedSession {
    try await ScriptedSession.open { agent in
      agent.resultQueues["session/list"] = [firstPage, secondPage]
      if let initialize {
        agent.results["initialize"] = initialize
      }
    }
  }

  /// Mounts the picker of a session, waits until the picker reports the end
  /// of its first refresh, and then renders it.
  ///
  /// The picker starts the refresh when it shows, so the report is certain
  /// to come: the end of the first page, its failure, or the skipped
  /// refresh of an agent that does not list its sessions.
  ///
  /// - Parameters:
  ///   - session: The scripted session.
  ///   - cwd: The working directory that filters the sessions, or `nil`.
  ///   - currentSession: The session that shows on screen, or `nil`.
  ///   - calls: The recorder of the call reports of the picker.
  ///   - presses: The recorder of the press reports of the picker.
  ///   - onOpen: The action for a resumed session.
  ///   - onNewSession: The new session action, or `nil` for no button.
  /// - Returns: The harness that shows the picker.
  static func mountPicker(
    _ session: ScriptedSession, cwd: AbsolutePath? = nil, currentSession: SessionId? = nil,
    calls: ReportRecorder<String?> = ReportRecorder(),
    presses: ReportRecorder<String> = ReportRecorder(),
    onOpen: @escaping (SessionModel) -> Void = { _ in }, onNewSession: (@MainActor () -> Void)? = nil
  ) async -> HostedViewHarness<some View> {
    let harness = HostedViewHarness(
      SessionListView(
        connection: session.connection, cwd: cwd, currentSession: currentSession, onOpen: onOpen,
        onNewSession: onNewSession
      )
      .environment(\.sessionListCallReport, calls.report)
      .environment(\.sessionListPressReport, presses.report),
      size: listSize)
    await harness.renderAfter { !calls.values.isEmpty }
    return harness
  }

  /// Presses the element with `identifier`, makes sure that the picker
  /// reports the press, waits until the picker reports the end of the call
  /// that the press starts, and then renders `harness`.
  ///
  /// - Parameters:
  ///   - identifier: The accessibility identifier of the button.
  ///   - harness: The harness that shows the picker.
  ///   - calls: The recorder of the call reports of the picker.
  ///   - presses: The recorder of the press reports of the picker.
  /// - Throws: The error of the press, or an issue when the picker does not
  ///   report the press.
  static func pressAndRenderTheCall(
    _ identifier: String, in harness: HostedViewHarness<some View>, calls: ReportRecorder<String?>,
    presses: ReportRecorder<String>
  ) async throws {
    let reportsBefore = calls.values.count
    let pressesBefore = presses.values.count
    try harness.perform(.press, on: identifier)
    // The picker reports the press in the same step as it starts the call,
    // so a press that started nothing stops the test here.
    try #require(Array(presses.values.dropFirst(pressesBefore)) == [identifier])
    await harness.renderAfter { calls.values.count > reportsBefore }
  }

  /// The identifiers of the rows that show.
  ///
  /// - Parameter harness: The harness that shows the picker.
  /// - Returns: The row identifiers, in view order.
  static func rowIdentifiers<Content: View>(in harness: HostedViewHarness<Content>) -> [String] {
    harness.accessibilityElements().compactMap(\.identifier).filter {
      $0.hasPrefix(SessionListView.rowIdentifierPrefix)
    }
  }

  /// The row identifier of a session id.
  ///
  /// - Parameter id: The raw session id.
  /// - Returns: The identifier of the row.
  static func row(_ id: String) -> String {
    SessionListView.rowIdentifier(for: SessionId(rawValue: id))
  }

  // MARK: - Paging

  @Test func theFirstPageShowsFromTheSessionsOfTheModel() async throws {
    let session = try await Self.openSession()
    defer { session.close() }
    let harness = await Self.mountPicker(session)
    defer { harness.close() }

    #expect(
      Self.rowIdentifiers(in: harness) == [
        Self.row(ScriptedSession.sessionID), Self.row(Self.closedSessionID),
      ])
    #expect(
      session.connection.sessions.map(\.sessionId.rawValue) == [
        ScriptedSession.sessionID, Self.closedSessionID,
      ])
    #expect(harness.element(identifier: SessionListView.loadMoreIdentifier)?.label == "Load More")
    #expect(session.agent.messages(method: "session/list").count == 1)
  }

  @Test func oneLoadMoreShowsTwoPagesAndSendsTheCursor() async throws {
    let session = try await Self.openSession()
    defer { session.close() }
    let calls = ReportRecorder<String?>()
    let presses = ReportRecorder<String>()
    let harness = await Self.mountPicker(session, calls: calls, presses: presses)
    defer { harness.close() }

    try await Self.pressAndRenderTheCall(
      SessionListView.loadMoreIdentifier, in: harness, calls: calls, presses: presses)

    #expect(
      Self.rowIdentifiers(in: harness) == [
        Self.row(ScriptedSession.sessionID), Self.row(Self.closedSessionID),
        Self.row(Self.secondPageSessionID),
      ])
    #expect(harness.element(identifier: SessionListView.loadMoreIdentifier) == nil)
    let lists = session.agent.messages(method: "session/list")
    #expect(lists.count == 2)
    #expect(lists.last?["params"]?["cursor"] == .string(Self.secondPageCursor))
  }

  @Test func aRefreshSendsTheWorkingDirectoryAndReplacesTheList() async throws {
    let session = try await Self.openSession()
    defer { session.close() }
    let calls = ReportRecorder<String?>()
    let presses = ReportRecorder<String>()
    let harness = await Self.mountPicker(
      session, cwd: AbsolutePath(rawValue: Self.listedDirectory), calls: calls, presses: presses)
    defer { harness.close() }
    #expect(!Self.rowIdentifiers(in: harness).isEmpty)

    try await Self.pressAndRenderTheCall(
      SessionListView.refreshIdentifier, in: harness, calls: calls, presses: presses)

    let lists = session.agent.messages(method: "session/list")
    #expect(
      lists.map { $0["params"]?["cwd"] } == [
        .string(Self.listedDirectory), .string(Self.listedDirectory),
      ])
    #expect(Self.rowIdentifiers(in: harness) == [Self.row(Self.secondPageSessionID)])
  }

  @Test func eachRowShowsTheTitleOrTheUntitledTitle() async throws {
    let session = try await Self.openSession()
    defer { session.close() }
    let harness = await Self.mountPicker(session)
    defer { harness.close() }

    let labels = harness.accessibilityElements().compactMap(\.label)
    #expect(labels.contains { $0.contains(Self.openSessionTitle) })
    #expect(labels.contains { $0.contains(SessionListView.untitledTitle) })
  }

  // MARK: - Session info

  /// The update patches the listed item of the open session in the
  /// connection model, so the test waits for that change of the list.
  @Test func aSessionInfoUpdateOfTheOpenSessionChangesItsRowTitle() async throws {
    let session = try await Self.openSession()
    defer { session.close() }
    let harness = await Self.mountPicker(session)
    defer { harness.close() }
    let connection = session.connection
    let sessionsBefore = connection.sessions

    try await session.sendUpdate(
      #"{"sessionUpdate": "session_info_update", "title": "\#(Self.renamedTitle)"}"#)
    await harness.renderAfter { connection.sessions != sessionsBefore }

    let labels = harness.accessibilityElements().compactMap(\.label)
    #expect(labels.contains { $0.contains(Self.renamedTitle) })
    #expect(!labels.contains { $0.contains(Self.openSessionTitle) })
    #expect(session.agent.messages(method: "session/list").count == 1)
  }

  // MARK: - Search

  @Test func theSearchTextFiltersTheRowsByTitleAndDirectory() async throws {
    let session = try await Self.openSession()
    defer { session.close() }
    let harness = await Self.mountPicker(session)
    defer { harness.close() }

    try SingleLineFieldChecks.type(
      "docs", intoFieldWith: SessionListView.searchIdentifier, in: harness)

    #expect(Self.rowIdentifiers(in: harness) == [Self.row(Self.closedSessionID)])
    #expect(session.connection.sessions.count == 2)
  }

  // MARK: - Resume

  /// The picker gives the resumed model to its open action before it
  /// reports the end of the call, so the action has the model after the
  /// report.
  @Test func aRowPressResumesTheSessionFromTheStartAndOpensItsModel() async throws {
    let session = try await Self.openSession()
    defer { session.close() }
    var opened: [SessionModel] = []
    let calls = ReportRecorder<String?>()
    let presses = ReportRecorder<String>()
    let harness = await Self.mountPicker(session, calls: calls, presses: presses) {
      opened.append($0)
    }
    defer { harness.close() }

    try await Self.pressAndRenderTheCall(
      Self.row(Self.closedSessionID), in: harness, calls: calls, presses: presses)

    #expect(opened.map(\.sessionId.rawValue) == [Self.closedSessionID])
    let resume = try #require(session.agent.messages(method: "session/resume").first)
    #expect(resume["params"]?["sessionId"] == .string(Self.closedSessionID))
    #expect(resume["params"]?["cwd"] == .string(Self.docsDirectory))
    #expect(resume["params"]?["replayFrom"] == .object(["type": .string("start")]))
    #expect(resume["params"]?["additionalDirectories"] == nil)
  }

  @Test func aRowPressSendsTheWorkingDirectoryAndEachAdditionalDirectoryOfTheRow() async throws {
    let session = try await ScriptedSession.open { agent in
      agent.results["initialize"] = ScriptedSession.additionalDirectoriesInitializeResult
      agent.resultQueues["session/list"] = [Self.directoriesPage]
    }
    defer { session.close() }
    var opened: [SessionModel] = []
    let calls = ReportRecorder<String?>()
    let presses = ReportRecorder<String>()
    let harness = await Self.mountPicker(session, calls: calls, presses: presses) {
      opened.append($0)
    }
    defer { harness.close() }

    try await Self.pressAndRenderTheCall(
      Self.row(Self.closedSessionID), in: harness, calls: calls, presses: presses)

    #expect(!opened.isEmpty)
    let resume = try #require(session.agent.messages(method: "session/resume").first)
    #expect(resume["params"]?["cwd"] == .string(Self.docsDirectory))
    #expect(
      resume["params"]?["additionalDirectories"]
        == .array(Self.listedAdditionalDirectories.map { .string($0) }))
    #expect(opened.first?.additionalDirectories.map(\.rawValue) == Self.listedAdditionalDirectories)
  }

  // MARK: - Move to Trash

  /// Opens the scripted session on an agent that serves the session Trash,
  /// with the first page and the page that the model loads after the trash.
  ///
  /// - Parameter failing: The methods that get an error.
  /// - Returns: The scripted session.
  static func openTrashSession(failing: Set<String> = []) async throws -> ScriptedSession {
    try await ScriptedSession.open { agent in
      agent.results["initialize"] = SessionTrashFixtures.initializeResult
      agent.resultQueues["session/list"] = [firstPage, secondPage]
      agent.failingMethods = failing
    }
  }

  @Test func moveToTrashSendsTheTrashAndTheRowGoesAwayWithTheItem() async throws {
    let session = try await Self.openTrashSession()
    defer { session.close() }
    let calls = ReportRecorder<String?>()
    let presses = ReportRecorder<String>()
    let harness = await Self.mountPicker(session, calls: calls, presses: presses)
    defer { harness.close() }

    try await Self.pressAndRenderTheCall(
      SessionListView.moveToTrashIdentifier(for: SessionId(rawValue: Self.closedSessionID)), in: harness,
      calls: calls,
      presses: presses)

    let trash = try #require(session.agent.messages(method: "_sah/session/trash").first)
    #expect(trash["params"]?["sessionId"] == .string(Self.closedSessionID))
    #expect(session.agent.messages(method: "session/delete").isEmpty)
    #expect(!session.connection.sessions.map(\.sessionId.rawValue).contains(Self.closedSessionID))
    #expect(!Self.rowIdentifiers(in: harness).contains(Self.row(Self.closedSessionID)))
  }

  @Test func aFailedMoveToTrashShowsTheErrorAndKeepsTheRow() async throws {
    let session = try await Self.openTrashSession(failing: ["_sah/session/trash"])
    defer { session.close() }
    let calls = ReportRecorder<String?>()
    let presses = ReportRecorder<String>()
    let harness = await Self.mountPicker(session, calls: calls, presses: presses)
    defer { harness.close() }

    try await Self.pressAndRenderTheCall(
      SessionListView.moveToTrashIdentifier(for: SessionId(rawValue: Self.closedSessionID)), in: harness,
      calls: calls,
      presses: presses)

    #expect(harness.element(identifier: SessionListView.failureIdentifier) != nil)
    #expect(Self.rowIdentifiers(in: harness).count == 2)
  }

  // MARK: - Capability flags

  /// The Open and Select actions of a row stand on the row, not on the
  /// controls in it, so VoiceOver offers no Open on the Move to Trash button.
  @Test func theMoveToTrashButtonHasNoActionOfTheRow() async throws {
    let session = try await Self.openTrashSession()
    defer { session.close() }
    let harness = await Self.mountPicker(session)
    defer { harness.close() }
    let button = SessionListView.moveToTrashIdentifier(for: SessionId(rawValue: Self.closedSessionID))

    let actions = try #require(harness.element(identifier: button)).customActions

    #expect(!actions.contains(AgentRowClicks.openActionName))
    #expect(!actions.contains(AgentRowClicks.selectActionName))
  }

  /// The list deletes no session at once: an agent that serves
  /// `session/delete` and no Trash gets no Move to Trash button.
  @Test func withNoTrashNoMoveToTrashControlShows() async throws {
    let session = try await Self.openSession(initialize: Self.deleteCapableInitialize)
    defer { session.close() }
    let harness = await Self.mountPicker(session)
    defer { harness.close() }

    #expect(!session.connection.canTrashSessions)
    #expect(Self.rowIdentifiers(in: harness).count == 2)
    let trashControls = harness.accessibilityElements().compactMap(\.identifier).filter {
      $0.hasPrefix(SessionListView.moveToTrashIdentifierPrefix)
    }
    #expect(trashControls.isEmpty)
  }

  /// The picker reports the refresh that it skips, in the same step as the
  /// decision. Thus no `session/list` can go out after the report.
  @Test func withNoSessionCapabilityTheListAndResumeAreHiddenAndNothingIsListed() async throws {
    let session = try await Self.openSession(initialize: Self.sessionlessInitialize)
    defer { session.close() }
    let calls = ReportRecorder<String?>()
    let harness = await Self.mountPicker(session, calls: calls)
    defer { harness.close() }

    #expect(calls.values == [nil])
    #expect(!session.connection.canListSessions)
    #expect(!session.connection.canResumeSessions)
    #expect(harness.element(identifier: SessionListView.unavailableIdentifier) != nil)
    #expect(Self.rowIdentifiers(in: harness).isEmpty)
    #expect(harness.element(identifier: SessionListView.refreshIdentifier) == nil)
    #expect(session.agent.messages(method: "session/list").isEmpty)
  }

  @Test func aFailedFirstPageShowsTheError() async throws {
    let session = try await ScriptedSession.open { $0.failingMethods = ["session/list"] }
    defer { session.close() }
    let harness = await Self.mountPicker(session)
    defer { harness.close() }

    #expect(harness.element(identifier: SessionListView.failureIdentifier) != nil)
    #expect(Self.rowIdentifiers(in: harness).isEmpty)
  }

  // MARK: - New session

  @Test func theNewSessionButtonCallsTheAction() async throws {
    let session = try await Self.openSession()
    defer { session.close() }
    var count = 0
    let harness = await Self.mountPicker(session, onNewSession: { count += 1 })
    defer { harness.close() }
    #expect(!Self.rowIdentifiers(in: harness).isEmpty)

    try harness.perform(.press, on: SessionListView.newSessionIdentifier)

    #expect(count == 1)
  }

  // MARK: - Thread close

  @Test func theCloseOfAThreadViewSendsSessionClose() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let visibility = Visibility()
    let harness = HostedViewHarness(
      ClosingHost(session: session, visibility: visibility), size: Self.listSize)
    defer { harness.close() }
    harness.render()
    let model = session.model

    visibility.showsThread = false
    harness.render()
    await ObservationWait.until(within: BoundedWait.defaultBound) { model.isClosed }

    let close = try #require(session.agent.messages(method: "session/close").first)
    #expect(close["params"]?["sessionId"] == .string(ScriptedSession.sessionID))
    #expect(model.isClosed)
    #expect(session.connection.session(for: model.sessionId) == nil)
  }

  /// The thread view reports its close decision when it goes away, in the
  /// same step as the decision, so the test knows that the view decided to
  /// send nothing. The `session/new` request after the decision is a fence:
  /// the frames go over the transport in order, so its answer comes after
  /// each frame that the close sent.
  @Test func withNoCloseCapabilityTheCloseOfAThreadViewSendsNothing() async throws {
    let session = try await ScriptedSession.open { agent in
      agent.results["initialize"] = Self.sessionlessInitialize
      agent.resultQueues["session/new"] = [
        Self.scriptedNewSessionResult, Self.fenceNewSessionResult,
      ]
    }
    defer { session.close() }
    let visibility = Visibility()
    let closes = ReportRecorder<Bool>()
    let harness = HostedViewHarness(
      ClosingHost(session: session, visibility: visibility)
        .environment(\.threadCloseReport, closes.report),
      size: Self.listSize)
    defer { harness.close() }
    harness.render()

    visibility.showsThread = false
    harness.render()
    await ObservationWait.until(within: BoundedWait.defaultBound) { !closes.values.isEmpty }
    _ = try await session.connection.newSession(
      NewSessionRequest(cwd: AbsolutePath(rawValue: Self.listedDirectory)))

    #expect(closes.values == [false])
    #expect(!session.connection.canCloseSessions)
    #expect(session.agent.messages(method: "session/close").isEmpty)
    #expect(!session.model.isClosed)
  }
}
