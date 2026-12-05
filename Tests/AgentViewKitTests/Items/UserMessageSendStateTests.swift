import AppKit
import EditorStyle
import EditorSwiftUI
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The send state of a ``UserMessageView``: the status symbol only, at the
/// trailing edge of the header line of the message, as the status symbol of
/// a tool call row.
///
/// Each test lays out the message in a window that is never ordered in
/// (``ControlProbe``), and reads the accessibility elements of the message.
@MainActor @Suite struct UserMessageSendStateTests {
  /// The text of each message: one short line.
  static let text = "Why does the build fail?"

  /// The most distance between two edges that the tests count as the same
  /// edge, in points.
  static let tolerance: CGFloat = 0.5

  /// The width of the layout of a fitting height, in points.
  static let layoutWidth: CGFloat = 400

  /// The frames of the elements with the identifiers, in one layout of the
  /// view.
  ///
  /// - Parameters:
  ///   - identifiers: The accessibility identifiers of the elements.
  ///   - view: The view to lay out.
  /// - Returns: The frame of each element, or `nil` for an identifier that
  ///   no single element has.
  static func frames(of identifiers: [String], in view: some View) async -> [CGRect?] {
    await ControlProbe.host(view) { hosting in
      identifiers.map { identifier in
        let elements = accessibilityElements(identifiedAs: identifier, under: hosting, includingScrollAreas: true)
        return elements.count == 1 ? elements.first.flatMap(accessibilityFrame(of:)) : nil
      }
    }
  }

  /// The fitting height of a view at ``layoutWidth``.
  ///
  /// - Parameter view: The view to measure.
  /// - Returns: The height.
  static func fittingHeight(of view: some View) -> CGFloat {
    NSHostingView(rootView: view.frame(width: layoutWidth)).fittingSize.height
  }

  /// Runs `body` with a user message entry in a send state.
  ///
  /// A sent entry comes from a preview transcript. A pending entry comes
  /// from a prompt that the preview sender never answers. A failed entry
  /// comes from the same prompt, after its task is cancelled.
  ///
  /// - Parameters:
  ///   - state: The send state of the entry.
  ///   - body: The work with the entry.
  /// - Returns: What `body` returns.
  /// - Throws: When the session holds no user message.
  static func withEntry<Value>(
    in state: SendState, _ body: (UserMessageEntry) async throws -> Value
  ) async throws -> Value {
    guard state != .sent else {
      let session = SessionModel.preview(transcript: [.user(text)])
      return try await body(try #require(PreviewFixtures.firstEntry(in: session, as: UserMessageEntry.self)))
    }
    let session = SessionModel.preview(requestSender: PreviewSessionRequestSender(answer: .never))
    let prompt = Task { try? await session.prompt([.text(TextContent(text: text))]) }
    defer { prompt.cancel() }
    await ObservationWait.until { session.transcript.count == 1 }
    let entry = try #require(PreviewFixtures.firstEntry(in: session, as: UserMessageEntry.self))
    if state == .failed {
      prompt.cancel()
      await ObservationWait.until { entry.sendState == .failed }
    }
    try #require(entry.sendState == state)
    return try await body(entry)
  }

  /// A production change that fails this test: the send state stands on a
  /// line of its own below the message, not on the header line.
  @Test func theSendStateStandsOnTheHeaderLine() async throws {
    let frames = try await Self.withEntry(in: .sent) { entry in
      await Self.frames(
        of: [UserMessageView.sendStateIdentifier(for: entry.id.rowKey), MessageHeader.roleIdentifier],
        in: UserMessageView(entry: entry))
    }
    let state = try #require(frames[0])
    let header = try #require(frames[1])

    #expect(abs(state.midY - header.midY) <= Self.tolerance)
  }

  /// A production change that fails this test: the send state stands at
  /// the leading edge of the message, or at its far trailing edge, not in
  /// the status column before the empty disclosure column.
  @Test func theSendStateStandsAtTheTrailingEdgeOfTheMessage() async throws {
    let frames = try await Self.withEntry(in: .sent) { entry in
      let key = entry.id.rowKey
      return await Self.frames(
        of: [UserMessageView.sendStateIdentifier(for: key), MessageRole.user.messageIdentifier(for: key)],
        in: UserMessageView(entry: entry))
    }
    let state = try #require(frames[0])
    let message = try #require(frames[1])

    // The send state stands in the status column: one symbol column, then
    // the spacing, then the empty disclosure column at the trailing edge, as
    // the status symbol and the chevron of a tool call row.
    let column = EditorStyle.defaultSymbolColumnWidth
    let expected = message.maxX - column - EditorStyle.default.spacing.s - column / 2
    // The accessibility frame of a symbol image is in whole points.
    #expect(abs(state.midX - expected) <= 1, "state \(state) message \(message)")
  }

  /// A production change that fails this test: the send state is a status
  /// label with a text, such as "Sent", in place of the symbol only.
  @Test(arguments: [SendState.pending, .sent, .failed])
  func theSendStateIsASymbolWithNoText(state: SendState) async throws {
    let role = try await Self.withEntry(in: state) { entry in
      await ControlProbe.read(
        UserMessageView.sendStateIdentifier(for: entry.id.rowKey), in: UserMessageView(entry: entry),
        accessibilityRole(of:))
    }

    #expect(role == NSAccessibility.Role.image.rawValue)
  }

  /// A production change that fails this test: the symbol of the send
  /// state loses the label of its status, so VoiceOver reads nothing.
  @Test(arguments: [SendState.pending, .sent, .failed])
  func theSendStateHasTheLabelOfItsStatus(state: SendState) async throws {
    let label = try await Self.withEntry(in: state) { entry in
      await ControlProbe.read(
        UserMessageView.sendStateIdentifier(for: entry.id.rowKey), in: UserMessageView(entry: entry),
        accessibilityLabel(of:))
    }

    #expect(label == EditorStatus(state).label)
  }

  /// A production change that fails this test: the symbol of the send
  /// state has no help tag, so a pointer over it tells nothing.
  @Test(arguments: [SendState.pending, .sent, .failed])
  func theSendStateHasTheLabelOfItsStatusAsItsHelpTag(state: SendState) async throws {
    let help = try await Self.withEntry(in: state) { entry in
      await ControlProbe.read(
        UserMessageView.sendStateIdentifier(for: entry.id.rowKey), in: UserMessageView(entry: entry)
      ) {
        accessibilityString("accessibilityHelp", of: $0)
      }
    }
    let status = EditorStatus(state)

    #expect(help == status.detail ?? status.label)
  }

  /// A production change that fails this test: the send state takes a line
  /// of its own, so a user message is taller than an agent message with the
  /// same text.
  @Test func theSendStateTakesNoLineOfItsOwn() async throws {
    let userHeight = try await Self.withEntry(in: .sent) { Self.fittingHeight(of: UserMessageView(entry: $0)) }
    let agentSession = SessionModel.preview(transcript: [.agent(Self.text)])
    let agentEntry = try #require(PreviewFixtures.firstEntry(in: agentSession, as: AgentMessageEntry.self))
    let agentHeight = Self.fittingHeight(of: AssistantMessageView(entry: agentEntry))

    #expect(abs(userHeight - agentHeight) <= Self.tolerance)
  }
}
