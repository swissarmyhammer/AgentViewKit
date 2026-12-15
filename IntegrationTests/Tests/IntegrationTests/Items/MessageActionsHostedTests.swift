import AgentViewKitDemoSupport
import AgentViewKitTestSupport
import EditorCommandsUI
import EditorTestSupport
import Foundation
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// Tests for the action row of a message in a window: copy, copy thread,
/// retry, edit, and the buttons of each sender.
///
/// Each action of a button runs in the press, and the press makes a render
/// pass. Only the retry sends a request, so only the retry test waits, on the
/// model and on the frames of the agent.
@Suite(.serialized, .hostedSerially) @MainActor struct MessageActionsHostedTests {
  /// The size of a window that shows a message and a composer.
  static let windowSize = CGSize(width: 480, height: 480)

  /// The text of the user message.
  static let question = "Read the README."

  /// The identifiers of the action buttons that the harness shows, in order.
  ///
  /// - Parameter harness: The harness.
  /// - Returns: The identifiers.
  static func shownActions<Content: View>(in harness: HostedViewHarness<Content>) -> [String] {
    let identifiers = Set(MessageActions.Action.allCases.map(\.identifier))
    return harness.accessibilityElements().compactMap(\.identifier).filter(identifiers.contains)
  }

  // MARK: - Session model

  #if DEBUG
    /// The text chunks of the agent message of ``openTurn()``.
    static let answerChunks = ["The README tells ", "how to build."]

    /// The number of entries of ``openTurn()``: a user message and an agent
    /// message.
    static let turnEntryCount = 2

    /// The number of user message entries after one retry.
    static let userEntryCountAfterRetry = 2

    /// The user message entry and the agent message entry of a session.
    struct SessionTurn {
      /// The scripted session.
      let session: ScriptedSession

      /// The user message entry.
      let user: UserMessageEntry

      /// The agent message entry.
      let agent: AgentMessageEntry
    }

    /// Opens a session, and sends a user message and an agent message from the
    /// agent. The agent message has two text chunks.
    ///
    /// - Returns: The session and its two message entries.
    /// - Throws: The error of the transport, or an issue when the model does
    ///   not hold the two entries.
    static func openTurn() async throws -> SessionTurn {
      let session = try await ScriptedSession.open()
      try await sendExchange(of: question, named: "actions", on: session)
      let model = session.model
      await ObservationWait.until(within: BoundedWait.defaultBound) {
        model.transcript.count == turnEntryCount
          && agentEntry(in: model)?.content.count == answerChunks.count
      }
      return SessionTurn(
        session: session, user: try #require(userEntries(in: model).first),
        agent: try #require(agentEntry(in: model)))
    }

    /// The text of the second user message of ``openConversation()``.
    static let followUp = "Now run the tests."

    /// Opens a session, and sends two exchanges from the agent: the user
    /// message ``question`` and its answer, then the user message
    /// ``followUp`` and its answer. Each answer has two text chunks.
    ///
    /// - Returns: The first and the second exchange, which share one session.
    /// - Throws: The error of the transport, or an issue when the model does
    ///   not hold the four entries.
    static func openConversation() async throws -> (first: SessionTurn, second: SessionTurn) {
      let session = try await ScriptedSession.open()
      try await sendExchange(of: question, named: "first", on: session)
      try await sendExchange(of: followUp, named: "second", on: session)
      let model = session.model
      await ObservationWait.until(within: BoundedWait.defaultBound) {
        model.transcript.count == 2 * turnEntryCount
          && agentEntries(in: model).allSatisfy { $0.content.count == answerChunks.count }
      }
      let users = userEntries(in: model)
      let agents = agentEntries(in: model)
      try #require(users.count == 2 && agents.count == 2)
      return (
        SessionTurn(session: session, user: users[0], agent: agents[0]),
        SessionTurn(session: session, user: users[1], agent: agents[1])
      )
    }

    /// Sends one user message and one agent message of ``answerChunks`` from
    /// the agent.
    ///
    /// - Parameters:
    ///   - text: The text of the user message.
    ///   - name: The start of the two message IDs.
    ///   - session: The session that receives the updates.
    /// - Throws: The error of the transport.
    private static func sendExchange(of text: String, named name: String, on session: ScriptedSession) async throws {
      try await session.sendUpdate(
        WireBlockJSON.makeChunk(
          "user_message_chunk", messageID: "\(name)-u", block: WireBlockJSON.makeText(text)))
      for chunk in answerChunks {
        try await session.sendUpdate(
          WireBlockJSON.makeChunk(
            "agent_message_chunk", messageID: "\(name)-m", block: WireBlockJSON.makeText(chunk)))
      }
    }

    /// The agent message entries of a session model, in transcript order.
    ///
    /// - Parameter model: The session model.
    /// - Returns: The entries.
    static func agentEntries(in model: SessionModel) -> [AgentMessageEntry] {
      model.transcript.compactMap(AgentMessageLookup.agentMessage(of:))
    }

    /// The user message entries of a session model, in transcript order.
    ///
    /// - Parameter model: The session model.
    /// - Returns: The entries.
    static func userEntries(in model: SessionModel) -> [UserMessageEntry] {
      model.transcript.compactMap(SessionTranscriptViewHostedTests.userMessage)
    }

    /// The first agent message entry of a session model.
    ///
    /// - Parameter model: The session model.
    /// - Returns: The entry, or `nil` when the model has none.
    static func agentEntry(in model: SessionModel) -> AgentMessageEntry? {
      model.transcript.lazy.compactMap(AgentMessageLookup.agentMessage(of:)).first
    }

    /// Shows `content` with the session model of `turn` and a pasteboard, and
    /// makes one render pass.
    ///
    /// - Parameters:
    ///   - turn: The session turn.
    ///   - pasteboard: The pasteboard of the copy buttons, one of
    ///     `NSPasteboard.withIsolated(_:)`, or `nil` for a test that copies
    ///     nothing.
    ///   - requestStartReport: The report that gets the method of each request
    ///     that a view starts, or `nil`.
    ///   - content: The view to show.
    /// - Returns: The harness.
    static func mount(
      _ turn: SessionTurn, pasteboard: NSPasteboard? = nil,
      requestStartReport: ObservationReport<String>? = nil, @ViewBuilder content: () -> some View
    ) -> HostedViewHarness<some View> {
      let harness = HostedViewHarness(size: windowSize) {
        content()
          .environment(\.sessionModel, turn.session.model)
          .transformEnvironment(\.pasteboard) { if let pasteboard { $0 = pasteboard } }
          .environment(\.requestStartReport, requestStartReport)
      }
      harness.render()
      return harness
    }

    @Test func retryOnAnAgentEntrySendsTheContentOfTheEarlierUserEntry() async throws {
      let turn = try await Self.openTurn()
      defer { turn.session.close() }
      let model = turn.session.model
      let starts = ReportRecorder<String>()
      let harness = Self.mount(turn, requestStartReport: starts.report) {
        MessageActions(entry: turn.agent)
      }
      defer { harness.close() }

      try harness.perform(.press, on: MessageActions.Action.retry.identifier)
      // The Retry button starts the prompt in the same step as the press, so a
      // press that started nothing stops the test here.
      try #require(starts.values == [ScriptedSession.promptMethod])
      await ObservationWait.until(within: BoundedWait.defaultBound) {
        Self.userEntries(in: model).count == Self.userEntryCountAfterRetry
          && !turn.session.agent.messages(method: ScriptedSession.promptMethod).isEmpty
      }

      let prompts = turn.session.agent.messages(method: ScriptedSession.promptMethod)
      #expect(prompts.map(ScriptedWireAgent.promptText(of:)) == [Self.question])
      let users = Self.userEntries(in: model)
      #expect(users.count == Self.userEntryCountAfterRetry)
      #expect(users.last?.content == turn.user.content)
      #expect(users.last?.origin == .local)
    }

    /// A production change that fails this test: Retry sends the first user
    /// message, or the last of the transcript, in place of the last user
    /// message before its own agent message.
    @Test(arguments: [0, 1])
    func retryInAConversationSendsTheUserMessageBeforeItsOwnAnswer(exchange: Int) async throws {
      let conversation = try await Self.openConversation()
      defer { conversation.first.session.close() }
      let turn = exchange == 0 ? conversation.first : conversation.second
      let expected = exchange == 0 ? Self.question : Self.followUp
      let starts = ReportRecorder<String>()
      let harness = Self.mount(turn, requestStartReport: starts.report) {
        MessageActions(entry: turn.agent)
      }
      defer { harness.close() }

      try harness.perform(.press, on: MessageActions.Action.retry.identifier)
      try #require(starts.values == [ScriptedSession.promptMethod])
      await ObservationWait.until(within: BoundedWait.defaultBound) {
        !turn.session.agent.messages(method: ScriptedSession.promptMethod).isEmpty
      }

      let prompts = turn.session.agent.messages(method: ScriptedSession.promptMethod)
      #expect(prompts.map(ScriptedWireAgent.promptText(of:)) == [expected])
    }

    /// A production change that fails this test: Edit puts the text of the
    /// first user message, or of the last, in place of the text of its own
    /// message.
    @Test(arguments: [0, 1])
    func editInAConversationSetsTheDraftToItsOwnMessage(exchange: Int) async throws {
      let conversation = try await Self.openConversation()
      defer { conversation.first.session.close() }
      let turn = exchange == 0 ? conversation.first : conversation.second
      let expected = exchange == 0 ? Self.question : Self.followUp
      let model = PromptInputHostedTestModel()
      let text = Binding(get: { model.text }, set: { model.text = $0 })
      let harness = Self.mount(turn) {
        MessageActions(entry: turn.user).environment(\.promptText, text)
      }
      defer { harness.close() }

      try harness.perform(.press, on: MessageActions.Action.edit.identifier)

      #expect(model.plainText == expected)
    }

    @Test func retryFindsNoUserEntryBeforeTheFirstEntry() async throws {
      let turn = try await Self.openTurn()
      defer { turn.session.close() }
      let transcript = turn.session.model.transcript
      let missing = TranscriptEntry.ID.local(UUID())

      #expect(MessageActions.lastUserEntry(before: turn.user.id, in: transcript) == nil)
      #expect(MessageActions.lastUserEntry(before: missing, in: transcript) == nil)
      #expect(MessageActions.lastUserEntry(before: turn.agent.id, in: transcript) === turn.user)
    }

    @Test func eachEntrySenderShowsItsButtons() async throws {
      let turn = try await Self.openTurn()
      defer { turn.session.close() }
      let userHarness = Self.mount(turn) { MessageActions(entry: turn.user) }
      let userActions = Self.shownActions(in: userHarness)
      userHarness.close()
      let agentHarness = Self.mount(turn) { MessageActions(entry: turn.agent) }
      defer { agentHarness.close() }

      #expect(
        userActions == ["message-copy", "message-copy-thread", "message-export", "message-edit"])
      #expect(
        Self.shownActions(in: agentHarness) == [
          "message-copy", "message-copy-thread", "message-export", "message-retry",
        ])
    }

    @Test func withNoSessionModelAnEntryRowShowsOnlyCopy() async throws {
      let turn = try await Self.openTurn()
      defer { turn.session.close() }
      try NSPasteboard.withIsolated { pasteboard in
        let harness = HostedViewHarness(size: Self.windowSize) {
          MessageActions(entry: turn.agent).environment(\.pasteboard, pasteboard)
        }
        defer { harness.close() }
        harness.render()

        #expect(Self.shownActions(in: harness) == [MessageActions.Action.copy.identifier])
        try pasteboard.expectOneCopy(of: Self.answerChunks.joined()) {
          try harness.perform(.press, on: MessageActions.Action.copy.identifier)
        }
      }
    }

    @Test func copyOnAnEntryWritesTheJoinedTextOfTheEntry() async throws {
      let turn = try await Self.openTurn()
      defer { turn.session.close() }
      try NSPasteboard.withIsolated { pasteboard in
        let harness = Self.mount(turn, pasteboard: pasteboard) { MessageActions(entry: turn.agent) }
        defer { harness.close() }

        try pasteboard.expectOneCopy(of: Self.answerChunks.joined()) {
          try harness.perform(.press, on: MessageActions.Action.copy.identifier)
        }
      }
    }

    @Test func copyThreadOnAnEntryWritesTheTextOfTheCopyCommand() async throws {
      let turn = try await Self.openTurn()
      defer { turn.session.close() }
      let expected = AgentCommandTarget.plainText(of: turn.session.model)
      #expect(!expected.isEmpty)
      try NSPasteboard.withIsolated { pasteboard in
        let harness = Self.mount(turn, pasteboard: pasteboard) { MessageActions(entry: turn.user) }
        defer { harness.close() }

        try pasteboard.expectOneCopy(of: expected) {
          try harness.perform(.press, on: MessageActions.Action.copyThread.identifier)
        }
      }
    }

    /// The footer stands under the user message only: each message's row of
    /// actions has a copy thread button with the same identifier, and a press
    /// needs exactly one.
    @Test func copyThreadInTheFooterOfAThreadViewRunsTheCopyThreadCommand() async throws {
      let turn = try await Self.openTurn()
      defer { turn.session.close() }
      let expected = AgentCommandTarget.plainText(of: turn.session.model)
      #expect(!expected.isEmpty)
      try NSPasteboard.withIsolated { pasteboard in
        let copyThread = MessageActions.Action.copyThread.identifier
        let harness = Self.mount(turn, pasteboard: pasteboard) {
          AgentThreadView(session: turn.session.model)
            .messageFooter { entry in
              if case .user = entry { MessageActions(entry: entry) }
            }
        }
        defer { harness.close() }
        #expect(Self.shownActions(in: harness).contains(copyThread))

        try pasteboard.expectOneCopy(of: expected) {
          try harness.perform(.press, on: copyThread)
        }
      }
    }

    /// The Export button in the footer of a thread view is the command button
    /// of Export as Markdown…: it shows the title of the verb, and it is
    /// enabled, because the thread has wire entries. The test does not press
    /// the button, because a press shows the save panel of the system.
    @Test func exportInTheFooterOfAThreadViewIsTheButtonOfTheExportCommand() async throws {
      let turn = try await Self.openTurn()
      defer { turn.session.close() }
      let export = MessageActions.Action.export.identifier
      let harness = Self.mount(turn) {
        AgentThreadView(session: turn.session.model)
          .messageFooter { entry in
            if case .user = entry { MessageActions(entry: entry) }
          }
      }
      defer { harness.close() }

      let element = try #require(harness.accessibilityElements().first { $0.identifier == export })

      #expect(element.label == AgentCommandVerb.exportMarkdown.title)
      #expect(element.isEnabled)
    }

    @Test func editOnAUserEntryPutsTheTextInTheComposerOfTheScope() async throws {
      let turn = try await Self.openTurn()
      defer { turn.session.close() }
      let model = PromptInputHostedTestModel()
      let harness = Self.mount(turn) {
        VStack {
          MessageActions(entry: turn.user)
          PromptInputHost(model: model)
        }
        .agentCommandScope(session: turn.session.model)
      }
      defer { harness.close() }

      try harness.perform(.press, on: MessageActions.Action.edit.identifier)

      #expect(model.plainText == Self.question)
    }

    @Test func editOnAUserEntrySetsThePromptTextBinding() async throws {
      let turn = try await Self.openTurn()
      defer { turn.session.close() }
      let model = PromptInputHostedTestModel()
      let text = Binding(get: { model.text }, set: { model.text = $0 })
      let harness = Self.mount(turn) {
        MessageActions(entry: turn.user).environment(\.promptText, text)
      }
      defer { harness.close() }

      try harness.perform(.press, on: MessageActions.Action.edit.identifier)

      #expect(model.plainText == Self.question)
    }
  #endif

  // MARK: - Export document

  @Test func theExportDocumentHasTheMarkdownType() {
    let document = MarkdownDocument(text: "# Title")

    #expect(document.text == "# Title")
    #expect(MarkdownDocument.readableContentTypes == [.markdown])
  }
}
