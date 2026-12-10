#if DEBUG
  @testable import AgentViewKit
  import AgentViewKitTestSupport
  import AppKit
  import AgentViewKitDemoSupport
  import EditorCommandsUI
  import EditorTestSupport
  import Foundation
  import FoundationModelsACP
  import FoundationModelsACPClient
  import SwiftUI
  import Testing

  /// The pending request cards over the client models (plan.md §3.2
  /// "Pending requests", §3.3 "Request-scoped elicitations", §11 decision 4).
  ///
  /// Each test shows a ``RequestDeck`` over a `SessionModel` or a
  /// `ConnectionModel` of a ``ScriptedSession``. The scripted agent sends the
  /// request, and the test reads the frames that the agent receives.
  @Suite(.serialized, .hostedSerially) @MainActor struct PendingRequestsSessionModelHostedTests {
    /// The size of the hosted cards.
    static let size = CGSize(width: 640, height: 480)

    /// The JSON-RPC id of the request that the agent sends to the client.
    static let agentRequestID = 100

    /// The comment that the reject tests send.
    static let comment = "Use the test file."

    /// The `allow_once` option of ``ScriptedSession/permissionParams``.
    static let allowOptionID = PermissionOptionId(rawValue: "yes")

    /// The `reject_once` option of ``ScriptedSession/permissionParams``.
    static let rejectOptionID = PermissionOptionId(rawValue: "no")

    /// The result that the agent receives for a cancelled permission request.
    static let cancelledPermissionResult = #"{"outcome": {"outcome": "cancelled"}}"#

    /// The result that the agent receives for a cancelled elicitation.
    static let cancelledElicitationResult = #"{"action": "cancel"}"#

    /// The method of a permission request.
    static let permissionMethod = "session/request_permission"

    /// The method of an elicitation request.
    static let elicitationMethod = "elicitation/create"

    /// The runs of the frame order test. Many runs find a race between the
    /// two frames. `@Test(arguments:)` reads the range outside the main actor.
    nonisolated static let frameOrderRuns = 1...100

    /// Decodes JSON text into an ACP JSON value.
    ///
    /// - Parameter text: The JSON text.
    /// - Returns: The value.
    static func json(_ text: String) throws -> JSONValue {
      try JSONDecoder().decode(JSONValue.self, from: Data(text.utf8))
    }

    /// The response frame that the agent received for the request with `id`.
    ///
    /// - Parameters:
    ///   - id: The JSON-RPC id of the request of the agent.
    ///   - session: The scripted session.
    /// - Returns: The frame, or `nil`.
    static func response(to id: Int, in session: ScriptedSession) -> JSONValue? {
      session.agent.response(to: Double(id))
    }

    /// Shows the deck of a session model.
    ///
    /// - Parameters:
    ///   - session: The scripted session.
    ///   - answerReport: The report that gets each answer of a permission
    ///     card, or `nil`.
    /// - Returns: The harness.
    static func mount(
      session: ScriptedSession, answerReport: ObservationReport<PermissionAnswer>? = nil
    ) -> HostedViewHarness<some View> {
      HostedViewHarness(size: size) {
        RequestDeck(session: session.model)
          .environment(\.permissionAnswerReport, answerReport)
          .transaction { $0.disablesAnimations = true }
      }
    }

    /// Shows the deck of a connection model.
    ///
    /// - Parameter connection: The connection model.
    /// - Returns: The harness.
    static func mount(connection: ConnectionModel) -> HostedViewHarness<some View> {
      HostedViewHarness(size: size) {
        RequestDeck(connection: connection)
          .transaction { $0.disablesAnimations = true }
      }
    }

    /// The identifier of the card container of a pending request.
    ///
    /// - Parameter id: The local id of the request.
    /// - Returns: The identifier.
    static func cardIdentifier(_ id: UUID) -> String {
      RequestDeck.identifier(for: id.uuidString)
    }

    /// The position of the prompt frame with `text` in the frames of `agent`.
    ///
    /// - Parameters:
    ///   - text: The text of the prompt.
    ///   - agent: The scripted agent.
    /// - Returns: The position, or `nil`.
    static func indexOfPrompt(withText text: String, in agent: ScriptedWireAgent) -> Int? {
      agent.received.firstIndex { frame in
        frame["method"]?.stringValue == ScriptedSession.promptMethod
          && ScriptedWireAgent.promptText(of: frame) == text
      }
    }

    /// Whether the transcript of `model` has a user message with `text`.
    ///
    /// - Parameters:
    ///   - text: The text of the message.
    ///   - model: The session model.
    /// - Returns: `true` when a user message entry has that text.
    static func transcriptHasUserMessage(withText text: String, in model: SessionModel) -> Bool {
      model.transcript.contains { entry in
        SessionTranscriptViewHostedTests.userMessage(entry).map {
          SessionTranscriptViewHostedTests.text(of: $0.content) == text
        } ?? false
      }
    }

    /// Watches the next change of the pending permissions of `model`.
    ///
    /// The change handler runs when the pending request goes away, before the
    /// change is done. It sets the flag when the transcript has no user message
    /// with `text` at that time, which shows that the answer came before the
    /// prompt. A prompt before the answer, or no change, leaves the flag clear.
    ///
    /// - Parameters:
    ///   - text: The text of the prompt that the answer comes before.
    ///   - model: The session model.
    /// - Returns: A flag that is not set yet.
    static func flagAnswerBeforePrompt(withText text: String, in model: SessionModel)
      -> ObservationFlag
    {
      ObservationFlag.observing {
        _ = model.pendingPermissions
      } when: {
        MainActor.assumeIsolated { !transcriptHasUserMessage(withText: text, in: model) }
      }
    }

    /// Whether the agent has the response to its request with `id`, and the
    /// session model holds no pending request.
    ///
    /// An answer from a card removes the request from the session model and
    /// sends the response frame. Both events are certain to come.
    ///
    /// - Parameters:
    ///   - id: The JSON-RPC id of the request of the agent.
    ///   - session: The scripted session.
    /// - Returns: `true` when both events came.
    static func isAnswered(_ id: Int, in session: ScriptedSession) -> Bool {
      response(to: id, in: session) != nil && session.model.pendingRequests.isEmpty
    }

    // MARK: - Permission

    @Test func aSelectedOptionGoesToTheAgentAndTheCardGoesAway() async throws {
      let session = try await ScriptedSession.open()
      defer { session.close() }
      var answers: [PermissionAnswer] = []
      let harness = Self.mount(
        session: session, answerReport: ObservationReport { answers.append($0) })
      defer { harness.close() }
      let model = session.model

      try await session.sendRequest(
        Self.permissionMethod, id: Self.agentRequestID, params: ScriptedSession.permissionParams)
      await harness.renderAfter { !model.pendingPermissions.isEmpty }
      let pending = try #require(model.pendingPermissions.first)
      #expect(harness.element(identifier: RequestDeck.identifier) != nil)
      #expect(harness.element(identifier: Self.cardIdentifier(pending.id)) != nil)
      #expect(harness.element(identifier: PermissionView.identifier) != nil)

      try harness.perform(.press, on: PermissionView.optionIdentifier(for: Self.allowOptionID))
      // The card reports its answer in the same step as it starts the answer
      // task, so a press that the card did not handle stops the test here.
      try #require(answers == [PermissionAnswer(option: Self.allowOptionID, comment: nil)])
      await harness.renderAfter { Self.isAnswered(Self.agentRequestID, in: session) }

      let response = try #require(Self.response(to: Self.agentRequestID, in: session))
      #expect(
        response["result"]
          == (try Self.json(#"{"outcome": {"outcome": "selected", "optionId": "yes"}}"#)))
      #expect(model.pendingPermissions.isEmpty)
      #expect(harness.element(identifier: Self.cardIdentifier(pending.id)) == nil)
      #expect(session.agent.messages(method: ScriptedSession.promptMethod).isEmpty)
    }

    /// A reject with a comment answers the request, and then sends the comment
    /// as a prompt.
    ///
    /// The card calls `selectPermission(_:option:)` before `prompt(_:meta:)`.
    /// The test reads that order in the client model: when the pending request
    /// goes away, the transcript has no user message with the comment yet.
    ///
    /// ``anAnswerWithACommentWritesTheResponseFrameBeforeThePromptFrame(run:)``
    /// examines the order of the two frames on the wire.
    @Test func aRejectWithACommentAnswersTheRequestBeforeItSendsThePrompt() async throws {
      let session = try await ScriptedSession.open()
      defer { session.close() }
      var answers: [PermissionAnswer] = []
      let harness = Self.mount(
        session: session, answerReport: ObservationReport { answers.append($0) })
      defer { harness.close() }
      let model = session.model

      try await session.sendRequest(
        Self.permissionMethod, id: Self.agentRequestID, params: ScriptedSession.permissionParams)
      await harness.renderAfter { !model.pendingPermissions.isEmpty }
      #expect(harness.element(identifier: PermissionView.identifier) != nil)
      try harness.perform(.press, on: PermissionView.rejectWithCommentIdentifier)
      try SingleLineFieldChecks.type(
        Self.comment, intoFieldWith: PermissionView.commentIdentifier, in: harness)
      let answeredBeforePrompt = Self.flagAnswerBeforePrompt(withText: Self.comment, in: model)
      try harness.perform(.press, on: PermissionView.commentSubmitIdentifier)
      // The card reports its answer in the same step as it starts the answer
      // task, so a Reject with Comment press that the card did not handle stops
      // the test here.
      try #require(
        answers == [PermissionAnswer(option: Self.rejectOptionID, comment: Self.comment)])
      let agent = session.agent
      await ObservationWait.until(within: BoundedWait.defaultBound) {
        Self.indexOfPrompt(withText: Self.comment, in: agent) != nil
          && Self.response(to: Self.agentRequestID, in: session) != nil
      }

      #expect(answeredBeforePrompt.isRaised)
      #expect(Self.transcriptHasUserMessage(withText: Self.comment, in: model))
      let response = try #require(Self.response(to: Self.agentRequestID, in: session))
      #expect(
        response["result"]
          == (try Self.json(#"{"outcome": {"outcome": "selected", "optionId": "no"}}"#)))
      #expect(model.pendingPermissions.isEmpty)
    }

    /// An answer with a comment writes the permission response frame before
    /// the prompt frame of the comment.
    ///
    /// `SessionModel.answerPermission(_:option:comment:reporting:)` sends the prompt
    /// only after `selectPermission(_:option:)` returns, and that call
    /// returns after the client writes the response frame. The scripted agent
    /// records the frames in arrival order. The test runs many times to find
    /// a race. It waits for the two frames with an observation wait, with no
    /// clock.
    ///
    /// - Parameter run: The number of the run, for the failure message.
    @Test(arguments: frameOrderRuns)
    func anAnswerWithACommentWritesTheResponseFrameBeforeThePromptFrame(run: Int) async throws {
      let session = try await ScriptedSession.open()
      defer { session.close() }
      let harness = Self.mount(session: session)
      defer { harness.close() }
      let model = session.model
      let agent = session.agent
      let requestID = Double(Self.agentRequestID)

      let pendingID = try await session.sendPermissionRequest(
        id: Self.agentRequestID, rendering: harness)
      model.answerPermission(pendingID, option: Self.rejectOptionID, comment: Self.comment)
      await ObservationWait.until(within: BoundedWait.defaultBound) {
        Self.indexOfPrompt(withText: Self.comment, in: agent) != nil
          && agent.index(ofResponseTo: requestID) != nil
      }

      let answer = try #require(agent.index(ofResponseTo: requestID))
      let prompt = try #require(Self.indexOfPrompt(withText: Self.comment, in: agent))
      #expect(answer < prompt, "Run \(run): the prompt frame came before the response frame.")
    }

    @Test func aSelectThroughTheModelRemovesTheCard() async throws {
      let session = try await ScriptedSession.open()
      defer { session.close() }
      let harness = Self.mount(session: session)
      defer { harness.close() }
      let pending = try await session.receivePermissionRequest(id: Self.agentRequestID)
      harness.render()
      #expect(harness.element(identifier: Self.cardIdentifier(pending.id)) != nil)

      await session.model.selectPermission(pending.id, option: Self.allowOptionID)
      harness.render()

      #expect(harness.element(identifier: Self.cardIdentifier(pending.id)) == nil)
      #expect(harness.element(identifier: PermissionView.identifier) == nil)
      let result = await session.result(ofRequest: Self.agentRequestID)
      #expect(
        result == (try Self.json(#"{"outcome": {"outcome": "selected", "optionId": "yes"}}"#)))
    }

    @Test func cancelAllPendingOnTheModelRemovesTheShownCards() async throws {
      let session = try await ScriptedSession.open()
      defer { session.close() }
      let harness = Self.mount(session: session)
      defer { harness.close() }
      let elicitationRequestID = Self.agentRequestID + 1
      let permission = try await session.receivePermissionRequest(id: Self.agentRequestID)
      let elicitation = try await session.receiveElicitation(
        id: elicitationRequestID, params: ScriptedSession.formElicitationParams)
      let cards = [permission.id, elicitation.id].map(Self.cardIdentifier)
      harness.render()
      // Only the front card is in the accessibility tree. The header counts
      // the two cards.
      #expect(harness.element(identifier: Self.cardIdentifier(permission.id)) != nil)
      #expect(
        harness.element(identifier: RequestDeck.positionIdentifier)?.label == "Request 1 of 2")

      session.model.cancelAllPending()
      let model = session.model
      await harness.renderAfter {
        model.pendingPermissions.isEmpty && model.pendingElicitations.isEmpty
      }

      #expect(cards.allSatisfy { harness.element(identifier: $0) == nil })
      #expect(
        await session.result(ofRequest: Self.agentRequestID)
          == (try Self.json(Self.cancelledPermissionResult)))
      #expect(
        await session.result(ofRequest: elicitationRequestID)
          == (try Self.json(Self.cancelledElicitationResult)))
    }

    // MARK: - Elicitation

    /// The answers that the buttons of an elicitation form give.
    enum ElicitationAnswer: CaseIterable {
      /// The Submit button.
      case accept

      /// The Decline button.
      case decline

      /// The Cancel button.
      case cancel

      /// The accessibility identifier of the button.
      @MainActor var buttonIdentifier: String {
        switch self {
        case .accept: ElicitationView.submitIdentifier
        case .decline: ElicitationView.declineIdentifier
        case .cancel: ElicitationView.cancelIdentifier
        }
      }

      /// The JSON text of the result that the agent receives.
      var expectedResult: String {
        switch self {
        case .accept: #"{"action": "accept", "content": {"name": "Ada"}}"#
        case .decline: #"{"action": "decline"}"#
        case .cancel: #"{"action": "cancel"}"#
        }
      }
    }

    @Test(arguments: ElicitationAnswer.allCases)
    func eachElicitationAnswerGoesToTheAgentAndTheCardGoesAway(answer: ElicitationAnswer)
      async throws
    {
      let session = try await ScriptedSession.open()
      defer { session.close() }
      let harness = Self.mount(session: session)
      defer { harness.close() }
      let model = session.model

      try await session.sendRequest(
        Self.elicitationMethod, id: Self.agentRequestID,
        params: ScriptedSession.formElicitationParams)
      await harness.renderAfter { !model.pendingElicitations.isEmpty }
      let pending = try #require(model.pendingElicitations.first)
      #expect(harness.element(identifier: ElicitationView.formIdentifier) != nil)
      #expect(harness.element(identifier: Self.cardIdentifier(pending.id)) != nil)

      try harness.perform(.press, on: answer.buttonIdentifier)
      // The model removes the answered elicitation in the same step as the
      // press, so a press that did not answer stops the test here.
      try #require(model.pendingElicitations.isEmpty)
      await harness.renderAfter { Self.isAnswered(Self.agentRequestID, in: session) }

      let response = try #require(Self.response(to: Self.agentRequestID, in: session))
      #expect(response["result"] == (try Self.json(answer.expectedResult)))
      #expect(model.pendingElicitations.isEmpty)
      #expect(harness.element(identifier: Self.cardIdentifier(pending.id)) == nil)
    }

    // MARK: - Request-scoped elicitation

    @Test func aLoginElicitationShowsInTheConnectionDeckAndGoesAwayWhenTheLoginEnds() async throws {
      let elicitationID = Self.agentRequestID
      let session = try await ScriptedSession.openWithLoginElicitation(id: elicitationID)
      defer { session.close() }
      let connection = session.connection
      let harness = Self.mount(connection: connection)
      defer { harness.close() }

      let login = session.startLogin()
      await harness.renderAfter { !connection.pendingElicitations.isEmpty }
      let pending = try #require(connection.pendingElicitations.first)
      #expect(harness.element(identifier: ElicitationView.formIdentifier) != nil)
      #expect(pending.requestMethod == ScriptedSession.loginMethod)
      #expect(harness.element(identifier: Self.cardIdentifier(pending.id)) != nil)

      session.agent.releaseHeldAnswer()
      try await login.boundedValue()
      await harness.renderAfter { connection.pendingElicitations.isEmpty }

      #expect(connection.pendingElicitations.isEmpty)
      #expect(harness.element(identifier: Self.cardIdentifier(pending.id)) == nil)
      await ObservationWait.until(within: BoundedWait.defaultBound) {
        Self.response(to: elicitationID, in: session) != nil
      }
      let response = try #require(Self.response(to: elicitationID, in: session))
      #expect(response["result"] == (try Self.json(#"{"action": "cancel"}"#)))
    }

    /// A decline in the card of the connection deck answers the login
    /// elicitation, and the card goes away.
    ///
    /// The scripted agent reads the next frame only after it sends its held
    /// answer to `auth/login`. Thus the test lets the login end before it
    /// waits for the response of the decline.
    @Test func aDeclineInTheConnectionDeckGoesToTheAgentAndTheCardGoesAway() async throws {
      let elicitationID = Self.agentRequestID
      let session = try await ScriptedSession.openWithLoginElicitation(id: elicitationID)
      defer { session.close() }
      let connection = session.connection
      let harness = Self.mount(connection: connection)
      defer { harness.close() }

      let login = session.startLogin()
      await harness.renderAfter { !connection.pendingRequests.isEmpty }
      let pending = try #require(connection.pendingElicitations.first)
      #expect(harness.element(identifier: RequestDeck.identifier) != nil)
      #expect(harness.element(identifier: Self.cardIdentifier(pending.id)) != nil)

      try harness.perform(.press, on: ElicitationView.declineIdentifier)
      // The connection model removes the declined elicitation in the same
      // step as the press, so a press that did not answer stops the test here.
      try #require(connection.pendingElicitations.isEmpty)
      session.agent.releaseHeldAnswer()
      try await login.boundedValue()
      await ObservationWait.until(within: BoundedWait.defaultBound) {
        Self.response(to: elicitationID, in: session) != nil && connection.pendingRequests.isEmpty
      }
      harness.render()

      let response = try #require(Self.response(to: elicitationID, in: session))
      #expect(response["result"] == (try Self.json(ElicitationAnswer.decline.expectedResult)))
      #expect(harness.element(identifier: Self.cardIdentifier(pending.id)) == nil)
    }
  }
#endif
