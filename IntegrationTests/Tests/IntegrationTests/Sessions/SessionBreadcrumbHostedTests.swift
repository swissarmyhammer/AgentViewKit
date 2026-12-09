import AgentViewKitTestSupport
import AppKit
import EditorCommands
import EditorCommandsUI
import EditorSwiftUI
import EditorTestSupport
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The path, the dropdowns, the marks, the fallback and the jump of the
/// breadcrumb, over the scripted session with children. The chain of three
/// sessions is only a test size: no check here knows a number of levels.
@Suite @MainActor struct SessionBreadcrumbHostedTests {
  /// The locale of the labels of the tests, whose list format puts a comma
  /// between two parts.
  static let locale = Locale(identifier: "en_US")

  static let reviewer = SessionId(rawValue: "reviewer")
  static let second = SessionId(rawValue: "second")
  static let linter = SessionId(rawValue: "linter")

  /// The mark of a crumb whose session, or a session below it, needs the
  /// user: the warning, which VoiceOver speaks as "needs your attention".
  static let attentionMark = EditorBreadcrumbMark.symbol(.severity(.warning), label: "needs your attention")

  /// A root, a child with a title, a second child, and a grandchild.
  static func openTree() async throws -> ScriptedSession {
    let session = try await ScriptedSession.open()
    try await session.announceChild(reviewer, title: "Reviewer")
    try await session.announceChild(second, title: "Second")
    try await session.announceChild(linter, title: "Linter", in: reviewer)
    return session
  }

  // MARK: - The title of the host

  @Test func theTitleOfTheHostNamesTheFirstCrumbAndNoOther() async throws {
    let session = try await Self.openTree()
    defer { session.close() }
    let path = try #require(session.session(Self.linter)).path

    let titles = AgentInfoHeader.titles(of: path, sessionTitle: "Agents")

    #expect(titles == ["Agents", "Reviewer", "Linter"])
  }

  @Test func withNoSessionTheTitleOfTheHostIsTheWholePath() {
    #expect(AgentInfoHeader.titles(of: [], sessionTitle: "Agents") == ["Agents"])
    #expect(AgentInfoHeader.titles(of: [], sessionTitle: nil).isEmpty)
  }

  // MARK: - Path

  @Test func thePathOfTheGrandchildHasTheRootTheChildAndTheGrandchild() async throws {
    let session = try await Self.openTree()
    defer { session.close() }

    let path = try #require(session.session(Self.linter)).path

    #expect(path.map(\.sessionId) == [session.model.sessionId, Self.reviewer, Self.linter])
  }

  @Test func theHeaderLabelReadsThePathOneNameAfterTheOther() {
    #expect(AgentInfoHeader.label(agent: "Agent", path: []) == "Path: Agent")
    #expect(
      AgentInfoHeader.label(agent: "Agent", path: ["Reviewer", "Linter"])
        == "Path: Agent, then Reviewer, then Linter")
  }

  // MARK: - Dropdowns

  @Test func theDropdownOfAChildListsItsSiblingsWithTheirState() async throws {
    let session = try await Self.openTree()
    defer { session.close() }
    let child = try #require(session.session(Self.reviewer))

    let labels = child.siblingsIncludingSelf.map { SessionStateText.choiceLabel(for: $0, locale: Self.locale) }

    #expect(labels == ["Reviewer, In progress", "Second, In progress"])
  }

  @Test func aSiblingWithAnOpenQuestionShowsTheCount() async throws {
    let session = try await Self.openTree()
    defer { session.close() }
    let other = try #require(session.session(Self.second))
    try await session.sendInOrder([.permission(id: 1, sessionId: Self.second)], to: other)

    let labels = try #require(session.session(Self.reviewer)).siblingsIncludingSelf.map { SessionStateText.choiceLabel(for: $0, locale: Self.locale) }

    #expect(labels.last == "Second, In progress, 1 open question, needs your attention")
  }

  // MARK: - Marks

  @Test func aQuestionOfTheGrandchildMarksTheCrumbsAboveItAndAnswerClearsThem() async throws {
    let session = try await Self.openTree()
    defer { session.close() }
    let grandchild = try #require(session.session(Self.linter))
    try await session.sendInOrder([.permission(id: 1, sessionId: Self.linter)], to: grandchild)

    #expect(SessionBreadcrumb.attentionMark(of: try #require(session.session(Self.reviewer))) == Self.attentionMark)
    #expect(session.model.needsAttention)

    let pending = try #require(grandchild.pendingPermissions.first)
    let option = try #require(pending.request.options.first)
    await grandchild.selectPermission(pending.id, option: option.optionId)
    await ObservationWait.until { !session.model.needsAttention }

    #expect(SessionBreadcrumb.attentionMark(of: try #require(session.session(Self.reviewer))) == nil)
  }

  // MARK: - Fallback

  @Test func aShownChildThatTheClientRemovedFallsBackToItsParent() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let call = ToolCallId(rawValue: "call-1")
    try await session.sendAgentToolCall(call, child: Self.reviewer)
    let child = try await session.announceChild(Self.reviewer, startedBy: call)
    #expect(child.nearestOpenAncestor === session.model)

    try await session.sendAgentToolCallResult(call, child: Self.reviewer)
    await ObservationWait.until { child.isClosed }

    #expect(child.isClosed)
    #expect(SessionFocus().resolve(in: session.model) === session.model)
  }

  // MARK: - Banner jump

  @Test func theBannerNamesTheDescendantThatWaitsAndNotItsAncestor() async throws {
    let session = try await Self.openTree()
    defer { session.close() }
    let grandchild = try #require(session.session(Self.linter))
    try await session.sendInOrder([.permission(id: 1, sessionId: Self.linter)], to: grandchild)

    let entry = try #require(session.model.waitingDescendant)

    #expect(entry.sessionId == Self.linter)
    #expect(WaitingDescendantBanner.message(for: entry).explanation.contains("Linter"))
  }

  @Test func theBannerExplanationIsThePathOfTheDescendant() async throws {
    let session = try await Self.openTree()
    defer { session.close() }
    let grandchild = try #require(session.session(Self.linter))
    try await session.sendInOrder([.permission(id: 1, sessionId: Self.linter)], to: grandchild)

    let entry = try #require(session.model.waitingDescendant)
    let explanation = WaitingDescendantBanner.message(for: entry, locale: Self.locale).explanation

    #expect(explanation.hasSuffix(" › Reviewer › Linter"), "\(explanation)")
  }

  @Test func aTreeWithNoQuestionHasNoWaitingDescendant() async throws {
    let session = try await Self.openTree()
    defer { session.close() }

    #expect(session.model.waitingDescendant == nil)
  }

  @Test func aChildThatFailedToRestoreShowsItsReason() {
    let message = UnconfirmedSessionBanner.message(for: .restoreFailed(reason: "The log is gone."))

    #expect(message?.explanation == "The log is gone.")
  }

  // MARK: - Tool row link

  @Test func theAgentsToolCallHoldsTheChildSession() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let call = ToolCallId(rawValue: "call-1")
    try await session.sendAgentToolCall(call, child: Self.reviewer)
    let child = try await session.announceChild(Self.reviewer, startedBy: call)

    let entry = session.model.transcript.compactMap { entry -> ToolCallEntry? in
      if case .toolCall(let call) = entry { call } else { nil }
    }.first

    #expect(entry?.childSession === child)
  }
}

/// The "Open session" button of an `agents` tool call in a thread view: the
/// action of the host (`AgentThreadView.threadOpenSession(_:)`), or the show
/// of the child in place when the host gave no action.
///
/// The thread is in a window of ``HostedViewHarness`` that is never ordered
/// in, so no window shows. The press is the accessibility press of the
/// button. A key goes through the application (`HostedViewHarness.sendKey`),
/// which makes the window key, so the suite runs under `.hostedSerially`.
@MainActor @Suite(.serialized, .hostedSerially) struct ToolCallOpenSessionHostedTests {
  /// The size of the window.
  static let windowSize = CGSize(width: 480, height: 480)

  /// The id of the child session.
  static let child = SessionId(rawValue: "reviewer")

  /// The id of the `agents` tool call that started the child.
  static let call = ToolCallId(rawValue: "call-1")

  /// The `messageId` of the message of the child.
  static let childMessageID = "child-message"

  /// The ids that the action of the host got, in order.
  final class OpenedSessions {
    /// The ids, in order.
    var ids: [SessionId] = []
  }

  /// A root session with an `agents` tool call and the live child of the
  /// call. The child has one agent message.
  ///
  /// - Returns: The scripted session.
  /// - Throws: An error when the session does not open, or when the child
  ///   does not show in the model.
  static func openTree() async throws -> ScriptedSession {
    let session = try await ScriptedSession.open()
    try await session.sendAgentToolCall(call, child: child)
    let made = try await session.announceChild(child, title: "Reviewer", startedBy: call)
    try await session.sendChildMessage("The review starts.", messageID: childMessageID, child: child)
    await ObservationWait.until { !made.transcript.isEmpty }
    return session
  }

  /// Mounts a thread view with each row expanded.
  ///
  /// - Parameter thread: The thread view of the root.
  /// - Returns: The harness of the view, after its first layout.
  static func mount(_ thread: AgentThreadView<EmptyView>) -> HostedViewHarness<some View> {
    let harness = HostedViewHarness(size: windowSize) {
      thread
        .environment(\.expandedBlocksStore, ExpandedBlocksStore { _ in true })
        .commandSystem(CommandSystem())
        .transaction { $0.disablesAnimations = true }
    }
    harness.render()
    PendingRunLoopBlocks.run()
    harness.render()
    return harness
  }

  /// The accessibility identifier of the "Open session" button of the call.
  ///
  /// - Parameter session: The scripted session.
  /// - Returns: The identifier.
  /// - Throws: An error when the root has no transcript entry.
  static func buttonIdentifier(in session: ScriptedSession) throws -> String {
    ToolCallChildLink.identifier(for: try #require(session.model.transcript.first).rowKey)
  }

  /// A production change that fails this test: the thread gives its rows
  /// `show(_:)` and not the action of the host.
  @Test func thePressRunsTheActionOfTheHostOneTime() async throws {
    let session = try await Self.openTree()
    defer { session.close() }
    let opened = OpenedSessions()
    let harness = Self.mount(
      AgentThreadView(session: session.model, connection: session.connection) { EmptyView() }
        .threadOpenSession { opened.ids.append($0) })
    defer { harness.close() }

    try harness.press(identifier: try Self.buttonIdentifier(in: session))

    #expect(opened.ids == [Self.child])
  }

  /// A production change that fails this test: the thread runs `show(_:)`
  /// as well as the action of the host, so the thread shows the child.
  @Test func withTheActionOfTheHostThePressKeepsTheRoot() async throws {
    let session = try await Self.openTree()
    defer { session.close() }
    let harness = Self.mount(
      AgentThreadView(session: session.model, connection: session.connection) { EmptyView() }
        .threadOpenSession { _ in })
    defer { harness.close() }
    let button = try Self.buttonIdentifier(in: session)

    try harness.press(identifier: button)
    PendingRunLoopBlocks.run()
    harness.render()

    #expect(harness.element(identifier: button) != nil)
  }

  /// A production change that fails this test: with no action of the host,
  /// the press does not show the child in place.
  @Test func withNoActionOfTheHostThePressShowsTheChildInPlace() async throws {
    let session = try await Self.openTree()
    defer { session.close() }
    let childKey = try #require(session.session(Self.child)?.transcript.first).rowKey
    let harness = Self.mount(
      AgentThreadView(session: session.model, connection: session.connection) { EmptyView() })
    defer { harness.close() }

    try harness.press(identifier: try Self.buttonIdentifier(in: session))
    PendingRunLoopBlocks.run()
    harness.render()

    #expect(harness.element(identifier: MessageRole.assistant.messageIdentifier(for: childKey)) != nil)
  }

  /// The crumb whose window rect holds the center of the first responder of
  /// the window.
  ///
  /// - Parameters:
  ///   - crumbs: The paths of the crumbs.
  ///   - system: The command system of the window.
  ///   - window: The window.
  /// - Returns: The path, or `nil` when no crumb holds the first responder.
  static func focusedCrumb(among crumbs: [FocusPath], in system: CommandSystem, window: NSWindow) -> FocusPath? {
    guard let responder = window.firstResponder as? NSView, let frame = WindowSpace.rect(of: responder) else {
      return nil
    }
    let center = CGPoint(x: frame.midX, y: frame.midY)
    return crumbs.first { system.geometry.rect(of: $0)?.contains(center) == true }
  }

  /// The crumb bar is a horizontal list (decision of the user, 2026-12-08):
  /// the Right Arrow and the Left Arrow move the focus to the next and the
  /// previous crumb (`nav.right`, `nav.left` of EditorKit), and the shown
  /// session does not change. The keys go through the key router of the
  /// window, as key events.
  ///
  /// A production change that fails this test: a kit verb, such as Go to
  /// Parent Session, takes an arrow on the crumbs and changes the shown
  /// session, or the arrows do not move the focus between the crumbs.
  @Test func theArrowsMoveTheFocusBetweenTheCrumbsAndKeepTheShownSession() async throws {
    let session = try await Self.openTree()
    defer { session.close() }
    let child = try #require(session.session(Self.child))
    let childKey = try #require(child.transcript.first).rowKey
    let childMessage = MessageRole.assistant.messageIdentifier(for: childKey)
    let system = CommandSystem()
    // The host installs the key router of EditorKit, so each key event goes
    // through the command system.
    let harness = HostedViewHarness(size: Self.windowSize) {
      AgentThreadView(session: session.model, connection: session.connection) { EmptyView() }
        .environment(\.expandedBlocksStore, ExpandedBlocksStore { _ in true })
        .commandLayer()
        .commandKeyRouting()
        .commandSystem(system)
        .transaction { $0.disablesAnimations = true }
    }
    defer { harness.close() }
    harness.render()
    // The press shows the child in place, so the crumbs are the root and the child.
    try harness.press(identifier: try Self.buttonIdentifier(in: session))
    PendingRunLoopBlocks.run()
    harness.render()
    try #require(harness.element(identifier: childMessage) != nil)
    let thread = FocusPath.root(AgentCommandTarget.segment(for: child))
    registerNavCommands(controller: NavModeController(system: system), layer: thread, into: &system.registry)
    let crumbs = [session.model.sessionId, Self.child].map {
      thread.appending(.editorBreadcrumb(id: $0.rawValue))
    }
    try #require(system.geometry.requestFocus(at: crumbs[0]))
    harness.render()
    await RunLoopBlockFence.afterPendingBlocks()
    harness.render()
    try #require(Self.focusedCrumb(among: crumbs, in: system, window: harness.window) == crumbs[0])

    try harness.sendKey(.rightArrow)
    await harness.render { Self.focusedCrumb(among: crumbs, in: system, window: harness.window) == crumbs[1] }
    #expect(Self.focusedCrumb(among: crumbs, in: system, window: harness.window) == crumbs[1])
    #expect(harness.element(identifier: childMessage) != nil)

    try harness.sendKey(.leftArrow)
    await harness.render { Self.focusedCrumb(among: crumbs, in: system, window: harness.window) == crumbs[0] }
    #expect(Self.focusedCrumb(among: crumbs, in: system, window: harness.window) == crumbs[0])
    #expect(harness.element(identifier: childMessage) != nil)
  }
}

/// The status texts, the controls and the menus of the tree.
@Suite @MainActor struct SessionStatusHostedTests {
  @Test func aRootSessionIsNeverUnconfirmed() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }

    #expect(session.model.status != .unconfirmed)
    #expect(session.model.canPrompt)
  }

  @Test func aConfirmedChildHasAKnownStateAndNoComposer() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let child = try await session.announceChild(SessionId(rawValue: "c"))

    #expect(child.status == .running)
    #expect(!child.canPrompt)
  }

  @Test func theFourStatusesReadDifferently() {
    let texts = [
      SessionStatus.unconfirmed.text, SessionStatus.restoreFailed(reason: "gone").text,
      SessionStatus.unknown.text, SessionStatus.idle(stopReason: nil, error: nil).text,
    ]

    #expect(Set(texts).count == 4)
    #expect(texts[1].contains("gone"))
  }

  @Test func theBannerSaysEachStatusInItsOwnWords() {
    let unconfirmed = UnconfirmedSessionBanner.message(for: .unconfirmed)
    let omitted = UnconfirmedSessionBanner.message(for: .unknown)

    #expect(unconfirmed?.title != omitted?.title)
    #expect(UnconfirmedSessionBanner.message(for: .running) == nil)
  }

  @Test func theChildrenMenuListsTheFirstOnesAndCountsTheRest() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    for index in 0..<5 { try await session.announceChild(SessionId(rawValue: "c\(index)")) }
    let entries = session.model.children.map(\.pathEntry)

    let split = ChildrenMenu.split(entries, limit: 3)

    #expect(split.listed.count == 3)
    #expect(split.more == 2)
    #expect(ChildrenMenu.split(entries).more == 0)
  }

  @Test func aMarkShowsTheSessionsThatNeedTheUser() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let child = try await session.announceChild(SessionId(rawValue: "c"))
    try await session.sendInOrder([.permission(id: 1, sessionId: child.sessionId)], to: child)

    #expect(SessionBreadcrumb.mark(of: child.pathEntry) == .severity(.warning))
  }

  /// The accessibility identifier of the view whose context menu holds the
  /// choices of a test.
  static let choicesIdentifier = "session-choices"

  /// The menu that AppKit builds from a choice of the shown session and a
  /// choice of a session that needs nothing, in this order. The menu comes
  /// from a right press that the harness makes and never posts, so no
  /// window shows and no view takes the focus.
  ///
  /// - Returns: The menu.
  /// - Throws: An error when the scripted session does not open, or when no
  ///   menu is under the view.
  static func choicesMenu() async throws -> NSMenu {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let shown = try await session.announceChild(SessionId(rawValue: "shown"))
    let other = try await session.announceChild(SessionId(rawValue: "other"))
    let harness = HostedViewHarness {
      Text(verbatim: "Choices")
        .accessibilityIdentifier(choicesIdentifier)
        .contextMenu {
          SessionBreadcrumb.choice(shown.pathEntry, isCurrent: true, locale: SessionBreadcrumbHostedTests.locale) { _ in }
          SessionBreadcrumb.choice(other.pathEntry, isCurrent: false, locale: SessionBreadcrumbHostedTests.locale) { _ in }
        }
    }
    return try #require(try harness.contextMenu(identifier: choicesIdentifier))
  }

  @Test func onlyTheChoiceOfTheShownSessionHasTheCheckMarkOfTheMenu() async throws {
    let menu = try await Self.choicesMenu()

    #expect(menu.items.map(\.state) == [.on, .off])
  }

  @Test func aChoiceThatNeedsNothingShowsNoIcon() async throws {
    let menu = try await Self.choicesMenu()

    try #require(menu.items.count == 2)
    #expect(menu.items[1].image == nil)
  }

  @Test func theBannerFindsAWaitingSiblingAndAWaitingAncestor() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let first = try await session.announceChild(SessionId(rawValue: "first"))
    let second = try await session.announceChild(SessionId(rawValue: "second"))
    try await session.sendInOrder([.permission(id: 1, sessionId: second.sessionId)], to: second)

    #expect(first.waitingElsewhere?.sessionId == second.sessionId)
    #expect(second.waitingElsewhere == nil)
  }

  @Test func theBannerFindsAWaitingAncestor() async throws {
    let session = try await ScriptedSession.open()
    defer { session.close() }
    let child = try await session.announceChild(SessionId(rawValue: "child"))
    try await session.sendInOrder([.permission(id: 1)], to: session.model)

    #expect(child.waitingElsewhere?.sessionId == session.model.sessionId)
  }

  @Test func anAgentsCallThatEndedShowsTheFinishedLabel() {
    #expect(ToolCallChildLink.isFinishedAgentCall(name: "agents", status: .completed))
    #expect(!ToolCallChildLink.isFinishedAgentCall(name: "agents", status: .inProgress))
    #expect(!ToolCallChildLink.isFinishedAgentCall(name: "shell", status: .completed))
  }
}
