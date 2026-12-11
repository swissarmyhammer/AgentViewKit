@testable import AgentViewKit
import Testing

/// Tests for the titles of the kit buttons that have no command (card
/// ^req2770). Each title uses title-style capitalization, as Apple's HIG
/// asks for each button title. Each test reads the title from the String
/// Catalog of the kit, and shows no view.
@MainActor struct ButtonTitleCaseTests {
  @Test func theAttachButtonOfADiffIsAttachToPrompt() {
    #expect(DiffView.attachTitle == "Attach to Prompt")
  }

  @Test func theCopyButtonOfACodeBlockIsCopyCode() {
    #expect(CodeBlockView.copyTitle == "Copy Code")
  }

  @Test func theCopyButtonOfACommandOutputIsCopyOutput() {
    #expect(CommandOutputView.copyTitle == "Copy Output")
  }

  @Test func theOpenButtonOfAChildSessionIsOpenSession() {
    #expect(ToolCallChildLink.openTitle == "Open Session")
  }

  @Test func theButtonOfAToolCallThatWaitsForAnAnswerIsWaitingForYourAnswer() {
    #expect(ToolCallView.waitingForAnswerTitle == "Waiting for Your Answer")
  }

  @Test func theReloadButtonOfTheSessionListIsReload() {
    #expect(SessionListView.reloadTitle == "Reload")
  }
}
