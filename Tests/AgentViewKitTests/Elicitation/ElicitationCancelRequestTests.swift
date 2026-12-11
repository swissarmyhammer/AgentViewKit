import EditorCommands
import EditorCommandsUI
import Testing

@testable import AgentViewKit

/// Tests of Cancel Request (`edit.cancel` at the scope of an elicitation
/// card): when it is available, the reason when it is not, and its rows in
/// the menus.
@Suite @MainActor struct ElicitationCancelRequestTests {
  /// A production change that fails this test: Cancel Request is available
  /// while the card cannot cancel its request, or it gives no reason.
  @Test func cancelRequestIsUnavailableWithItsReasonWhileTheCardCannotCancel() {
    let bed = ElicitationDefaultActionBed(isComplete: true, canCancel: false)
    defer { bed.mount.detach() }

    #expect(bed.system.registry.availability(of: .cancel, at: bed.cardPath) == .elicitationCannotCancel)
  }

  /// A production change that fails this test: Cancel Request does not run
  /// the cancel block of the card when the card can cancel.
  @Test func cancelRequestRunsTheCancelOfTheCard() {
    let bed = ElicitationDefaultActionBed(isComplete: true)
    defer { bed.mount.detach() }

    #expect(bed.system.registry.perform(.cancel, at: bed.cardPath))

    #expect(bed.runs == ["cancel"])
  }

  /// A production change that fails this test: the context menu of the card
  /// has no row of Cancel Request, or the row is not after Send Answer and
  /// Decline Request.
  @Test func theContextMenuOfTheCardEndsWithCancelRequest() {
    let bed = ElicitationDefaultActionBed(isComplete: true)
    defer { bed.mount.detach() }

    let ids = bed.system.registry.contextMenuMirror(at: bed.cardPath, unavailable: .disable).map(\.id)

    #expect(ids.suffix(3) == [.submitElicitation, .declineElicitation, .cancel])
  }

  /// A production change that fails this test: the row of Cancel Request has
  /// the place of Copy Request, or a place after it, so the context menu of
  /// the card puts Copy Request between the answers of the card.
  @Test func theRowOfCancelRequestComesBeforeTheRowOfCopyRequest() throws {
    let cancel = try #require(CommandDefinition.cancelRequest(isAvailable: { true }) {}.contextMenu)
    let copy = try #require(AgentCommandVerb.copyRequest.contextMenu)

    #expect((cancel.group, cancel.order) < (copy.group, copy.order))
  }
}

/// Tests of the button titles of the commands of an elicitation card: each
/// title says the result of the button (HIG Alerts), and Cancel stays
/// "Cancel".
@Suite @MainActor struct ElicitationButtonTitleTests {
  /// A production change that fails this test: the command of the positive
  /// button has a title that does not say the result, such as "Submit
  /// Answer".
  @Test func theCommandOfThePositiveButtonIsSendAnswer() {
    let definition = CommandDefinition.submitElicitation(isAvailable: { true }) { _ in }

    #expect(CommandTestSupport.staticText(of: definition.title) == "Send Answer")
  }

  /// A production change that fails this test: the button of Send Answer
  /// has a name of its own, so the button and its command have two names.
  @Test func theButtonOfSendAnswerHasTheNameOfItsCommand() {
    let definition = CommandDefinition.submitElicitation(isAvailable: { true }) { _ in }

    #expect(definition.buttonTitle == nil)
  }

  /// A production change that fails this test: the button of Cancel Request
  /// has a title that is not "Cancel" (HIG Alerts: "Always use “Cancel” to
  /// title a button that cancels the alert’s action.").
  @Test func theButtonOfCancelRequestSaysCancel() {
    let definition = CommandDefinition.cancelRequest(isAvailable: { true }) {}

    #expect(definition.buttonTitle.flatMap(CommandTestSupport.staticText(of:)) == "Cancel")
  }
}
