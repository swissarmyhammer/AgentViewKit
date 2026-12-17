import EditorCore
import EditorInspector
import EditorInspectorTestSupport
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit

/// The fail-closed name check of EditorKit over each inspection of the kit:
/// a text row whose key names a token, a key, a secret or a password must
/// carry a secrecy marking (`Field.secrecy(_:)`).
///
/// No row of the kit holds a secret today. A new row with such a key and no
/// marking fails this suite.
@MainActor @Suite struct InspectionSecretRowsTests {
  @Test func eachRowOfTheClientModelInspectionsThatNamesASecretIsMarked() {
    SessionModel.inspection.expectSecretRowsMarked()
    ConnectionModel.inspection.expectSecretRowsMarked()
    MCPServerItem.inspection.expectSecretRowsMarked()
  }

  /// The inspection of an agent message has the Generation group
  /// (`GenerationInspection`), whose token count rows are text rows that
  /// name tokens (a count, not a secret), so the check allows their keys.
  @Test func eachRowOfTheTranscriptEntryInspectionsThatNamesASecretIsMarked() {
    ToolCallEntry.inspection.expectSecretRowsMarked()
    TerminalEntry.inspection.expectSecretRowsMarked()
    UserMessageEntry.inspection.expectSecretRowsMarked()
    AgentMessageEntry.inspection.expectSecretRowsMarked(allowing: ["tokens-in", "cached-tokens", "tokens-out"])
    ThoughtEntry.inspection.expectSecretRowsMarked()
    SessionMessageEntry.inspection.expectSecretRowsMarked()
    PlanTranscriptEntry.inspection.expectSecretRowsMarked()
    CompactionEntry.inspection.expectSecretRowsMarked()
    ErrorEntry.inspection.expectSecretRowsMarked()
    UnknownEntry.inspection.expectSecretRowsMarked()
  }

  @Test func eachRowOfTheAttachmentInspectionThatNamesASecretIsMarked() {
    AttachmentInspector.inspection.expectSecretRowsMarked()
  }

  /// The command line of a terminal can hold a credential, so its row has
  /// EditorKit's `credential` secrecy: it shows in plain text, and no log or
  /// dump holds it.
  @Test func theCommandRowOfATerminalIsACredential() throws {
    let fields = TerminalEntry.inspection.groups.flatMap(\.fields)
    let command = try #require(fields.first { $0.key == "command" })

    #expect(command.secrecy == .credential)
  }

  /// The input and the output of a tool can hold a credential, so the two
  /// JSON rows of a tool call have EditorKit's `credential` secrecy.
  @Test(arguments: ["raw-input", "raw-output"]) func theJSONRowsOfAToolCallAreCredentials(key: String) throws {
    let fields = ToolCallEntry.inspection.groups.flatMap(\.fields)
    let row = try #require(fields.first { $0.key == key })

    #expect(row.secrecy == .credential)
  }
}
