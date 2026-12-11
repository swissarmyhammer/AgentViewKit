import EditorSwiftUI
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// Tests of the card content of ``ErrorView``. The hosted tests of the error
/// rows of a session are in `SessionEntryRowsHostedTests`.
///
/// The card shows the plain message of the agent first. The code and the
/// data are behind the disclosure of the card (HIG Alerts: avoid a title like
/// "Error 329347 occurred"; card ^twkd2yt).
@Suite @MainActor struct ErrorViewContentTests {
  /// The JSON-RPC code of the test ACP error.
  static let acpCode = -32_603

  /// The message of the test ACP error.
  static let message = "The disk is full."

  /// A production change that fails this test: the title of the card is a
  /// fixed text, and the message of the agent is not first.
  @Test func theTitleIsTheMessageOfTheAgent() {
    #expect(ErrorView.content(code: Self.acpCode, message: Self.message).title == Self.message)
  }

  /// A production change that fails this test: the detail of the card puts
  /// the message beside the code, or leaves the code out.
  @Test func theDetailIsTheCodeAlone() {
    #expect(ErrorView.content(code: Self.acpCode, message: Self.message).detail == "Error code: -32603")
  }

  /// A production change that fails this test: an error with no message
  /// gives a card with an empty title.
  @Test func anEmptyMessageGivesAPlainTitle() {
    #expect(ErrorView.content(code: Self.acpCode, message: " ").title == "The agent sent an error")
  }

  /// A production change that fails this test: the details of a card with
  /// no message show an empty line, or repeat the plain title.
  @Test func anEmptyMessageGivesNoMessageLine() {
    #expect(ErrorView.content(code: Self.acpCode, message: " ").message == nil)
  }

  @Test func theSymbolIsTheErrorSymbol() {
    #expect(
      ErrorView.content(code: Self.acpCode, message: Self.message).symbolName
        == EditorSymbol.severity(.error).systemImage)
  }

  @Test func differentCodesGiveDifferentDetails() {
    let first = ErrorView.content(code: Self.acpCode, message: "failed")
    let second = ErrorView.content(code: Self.acpCode - 1, message: "failed")

    #expect(first.title == second.title)
    #expect(first.detail != second.detail)
  }

  // MARK: - Row heights

  /// A production change that fails this test: a closed error card still
  /// shows the line of the code, so the row height counts a line that the
  /// card does not show.
  @Test func aClosedCardIsTheHeaderLineAlone() throws {
    let entry = try #require(
      PreviewFixtures.entry(.error(code: .internalError, message: Self.message), as: ErrorEntry.self))

    #expect(TranscriptRowContent(entry: .error(entry), isExpanded: false).kind == .collapsedError)
  }

  /// A production change that fails this test: an open error card gets a
  /// height from a chrome rule that does not hold the code and the data.
  @Test func anOpenCardIsMeasured() throws {
    let entry = try #require(
      PreviewFixtures.entry(.error(code: .internalError, message: Self.message), as: ErrorEntry.self))

    #expect(TranscriptRowContent(entry: .error(entry), isExpanded: true).kind == .uncovered)
  }
}
