import AppKit
import EditorStyle
import EditorSwiftUI
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing
import UniformTypeIdentifiers

@testable import AgentViewKit

/// The kit shows no tooltip (the user, 2026-12-10: "no help text in the
/// UI"; card ^zs51pw4). The data of each former tooltip shows as content, as
/// the accessibility hint, or in the accessibility label.
///
/// On macOS, SwiftUI puts the text of a tooltip in the AX help of an element,
/// the same place as the accessibility hint. So an element with no AX help
/// shows no tooltip. Each test lays out the view in a window that is never
/// ordered in (``ControlProbe``), and reads one element.
///
/// A tooltip on a child of an `.accessibilityElement(children: .ignore)`
/// element, such as the title of an error card, a step of a plan or the item
/// of the state line, puts no text in the AX help, and AppKit keeps no
/// record of a SwiftUI tooltip. No test can see such a tooltip, so these
/// tests check the elements whose tooltip was in the AX help.
@MainActor @Suite struct NoTooltipTests {
  /// The text of each fixture message and step.
  static let text = "Rename the search function"

  // MARK: - Fixtures

  /// The card of an error with ``text`` as its message, with its details
  /// open.
  static func openErrorCard() throws -> some View {
    let entry = try #require(PreviewFixtures.entry(.error(code: .internalError, message: text), as: ErrorEntry.self))
    return ErrorView(entry: entry).environment(\.expandedBlocksStore, ExpandedBlocksStore { _ in true })
  }

  /// The row of a message from a child session, with ``text`` as its
  /// content.
  static func sessionMessage() throws -> SessionMessageView {
    let item = PreviewTranscriptItem.update(
      .sessionMessage(
        SessionMessage(
          messageId: MessageId(rawValue: "mail"), content: .value([.text(TextContent(text: text))]),
          senderSessionId: .value(SessionId(rawValue: "child-1")))))
    return SessionMessageView(entry: try #require(PreviewFixtures.entry(item, as: SessionMessageEntry.self)))
  }

  /// The row of message actions of an agent message, where the host cannot
  /// fork for `reason`. The row has no command scope.
  static func messageActions(forkUnavailable reason: String) throws -> some View {
    let session = SessionModel.preview(transcript: [.agent(text)])
    let entry = try #require(PreviewFixtures.firstEntry(in: session, as: AgentMessageEntry.self))
    return MessageActions(entry: .agent(entry))
      .environment(\.sessionModel, session)
      .onForkFromHere(unavailableReason: reason) { _ in }
  }

  /// The id of the image attachment of ``notAcceptedImage``.
  static let imageID = AttachmentID("image")

  /// An image attachment, which an agent with no image capability does not
  /// accept.
  static let notAcceptedImage = Attachment(
    id: imageID, url: URL(fileURLWithPath: "/tmp/photo.png"), type: .png, name: "photo.png")

  /// An attachment that shows as a chip.
  static let archive = Attachment(
    id: AttachmentID("archive"), url: URL(fileURLWithPath: "/tmp/archive.zip"), type: .zip, name: "archive.zip")

  // MARK: - A status symbol

  /// A production change that fails this test: a status with no detail has
  /// its label as a tooltip.
  @Test func aStatusWithNoDetailHasNoHint() async throws {
    let symbol = StatusSymbol(status: EditorStatus(SendState.sent), identifier: "status")

    let hint = try #require(await ControlProbe.hint(of: "status", in: symbol))

    #expect(hint == nil)
  }

  /// A production change that fails this test: the detail of a status is
  /// not its accessibility hint, so VoiceOver does not read it.
  @Test func theDetailOfAStatusIsItsHint() async throws {
    let symbol = StatusSymbol(status: EditorStatus(ToolCallStatus.unknown("paused")), identifier: "status")

    let hint = try #require(await ControlProbe.hint(of: "status", in: symbol))

    #expect(hint == "paused")
  }

  // MARK: - A tool button of a row

  /// A production change that fails this test: the Copy button of a command
  /// output has its title as its tooltip.
  @Test func theCopyButtonOfACommandOutputHasNoTooltip() async throws {
    let output = CommandOutputView(command: "swift build", output: "Build complete.", exitCode: 0)

    let hint = try #require(await ControlProbe.hint(of: CommandOutputView.copyIdentifier, in: output))

    #expect(hint == nil)
  }

  // MARK: - Message actions

  /// A production change that fails this test: the reason that a button of
  /// a message is disabled is not its accessibility hint, so VoiceOver does
  /// not read why.
  @Test func theReasonOfADisabledMessageButtonIsItsHint() async throws {
    let reason = "This agent cannot fork a session."
    let row = try Self.messageActions(forkUnavailable: reason)

    let hint = try #require(await ControlProbe.hint(of: MessageActions.Action.fork.identifier, in: row))

    #expect(hint == reason)
  }

  // MARK: - An error

  /// A production change that fails this test: the open details of an error
  /// card do not show the whole message, so a message that the title line
  /// cuts shows in no place.
  @Test func theOpenDetailsOfAnErrorCardShowTheWholeMessage() async throws {
    // A text element gives its text as its value.
    let message = await ControlProbe.read(
      ErrorView.messageIdentifier, in: try Self.openErrorCard(), accessibilityValue(of:))

    #expect(message == Self.text)
  }

  // MARK: - A message of a session

  /// A production change that fails this test: the line of the participants
  /// of a session message has its text as its tooltip.
  @Test func aSessionMessageHasNoTooltip() async throws {
    let hints = await ControlProbe.hints(in: try Self.sessionMessage())

    #expect(hints.isEmpty)
  }

  // MARK: - Attachments

  /// A production change that fails this test: the view of a file has
  /// "Show in the inspector" as its tooltip, and no hint that tells what a
  /// press does.
  @Test func theViewOfAFileHasTheInspectorHint() async throws {
    let hint = try #require(
      await ControlProbe.hint(of: AttachmentView.identifier(for: .chip), in: AttachmentView(Self.archive)))

    #expect(hint == "Shows the file in the inspector.")
  }

  /// A production change that fails this test: the mark of a file that the
  /// agent does not accept has a tooltip, and no hint that tells that the
  /// prompt does not send the file.
  @Test func theNotAcceptedMarkHasTheHintThatThePromptDoesNotSendTheFile() async throws {
    let chips = AttachmentChips(attachments: .constant([Self.notAcceptedImage]))

    let hint = try #require(
      await ControlProbe.hint(of: AttachmentChips.notAcceptedIdentifier(for: Self.imageID), in: chips))

    #expect(hint == "The prompt does not send this file.")
  }
}
