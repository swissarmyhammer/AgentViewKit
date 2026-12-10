@testable import AgentViewKit
import AgentViewKitTestSupport
import EditorCommands
import EditorCommandsTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import Testing

/// Tests for Send Now (``AgentCommandVerb/sendNow``), run with no key.
///
/// Each test makes a preview session model from values, with no wire, and
/// sets its state with `apply(_:)`, which folds the state at once. The
/// composer is a hook that counts its submits. No test waits.
@MainActor struct SendNowCommandTests {
  /// The running state: a turn runs.
  static let running = StateUpdate.running(RunningStateUpdate())

  /// The fixture of a thread scope whose composer can submit or not, and
  /// the count of its submits.
  ///
  /// - Parameters:
  ///   - state: The state of the session, or `nil` for no state.
  ///   - canSubmit: Whether the composer has a draft to send.
  ///   - submits: The count of the submits of the composer.
  /// - Returns: The fixture.
  static func makeFixture(
    state: StateUpdate?, canSubmit: Bool, submits: CallCounter = CallCounter()
  ) -> AgentCommandsTests.Fixture {
    let model = SessionModel.preview(requestSender: PreviewSessionRequestSender())
    if let state {
      model.apply(.stateUpdate(state))
    }
    return AgentCommandsTests.makeFixture(session: model) { target in
      target.composer = AgentComposerHook(
        owner: ObjectIdentifier(target), canSubmit: { canSubmit },
        submit: {
          submits.count += 1
          return nil
        },
        load: { _ in }, focus: { true })
    }
  }

  @Test func sendNowSubmitsTheComposerWhileATurnRuns() {
    let submits = CallCounter()
    let fixture = Self.makeFixture(state: Self.running, canSubmit: true, submits: submits)

    #expect(fixture.system.perform(AgentCommandVerb.sendNow.id))
    #expect(submits.count == 1)
  }

  @Test func sendNowIsNotAvailableWhileNoTurnRuns() throws {
    let fixture = Self.makeFixture(state: .idle(IdleStateUpdate()), canSubmit: true)

    #expect(try !AgentCommandsTests.isAvailable(.sendNow, in: fixture))
  }

  @Test func sendNowIsNotAvailableWithAnEmptyDraft() throws {
    let fixture = Self.makeFixture(state: Self.running, canSubmit: false)

    #expect(try !AgentCommandsTests.isAvailable(.sendNow, in: fixture))
  }

  @Test func sendNowWithATextPayloadStartsAPromptWhileATurnRuns() throws {
    let fixture = Self.makeFixture(state: Self.running, canSubmit: false)

    #expect(fixture.system.perform(AgentCommandVerb.sendNow.id, payload: AgentCommandPayload.text("Now.")))
  }

  @Test func theTitleOfSendNowIsSendNow() {
    #expect(AgentCommandVerb.sendNow.title == "Send Now")
  }
}
