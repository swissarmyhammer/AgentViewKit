// The frame checks of the sections of an expanded tool call.
import AppKit
import EditorStyle
import EditorTestSupport
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The header line of an expanded tool call and the header line of each
/// section of the call stand in one set of columns (the user, 2026-12-06):
/// one symbol x, one title x, one action x and one status x.
///
/// The test lays out one `ConversationView` with a user message, a thought
/// and an expanded `execute` call that has an input, a command output with
/// the exit code of a failure, and an output. The window is never ordered in
/// (``ControlProbe``). The test reads the frames of the elements.
@MainActor @Suite struct ToolCallSectionColumnTests {
  /// The most distance between two edges that the test counts as one, in
  /// points: a 1x screen snaps a frame to a whole point.
  static let tolerance: CGFloat = 1

  /// The size of the layout.
  static let size = CGSize(width: 420, height: 900)

  /// The command of the call.
  static let command = "swift test"

  /// The exit code of the command, a failure.
  static let exitCode = 1

  /// The distance between the middles of two columns that stand side by side.
  static let columnStep = EditorStyle.defaultSymbolColumnWidth + EditorStyle.default.spacing.s

  /// The frames of the elements of the rows, by accessibility identifier.
  /// An identifier that more than one element has, such as the title of a
  /// code block, has one frame for each element.
  static func frames() async -> [String: [CGRect]] {
    let call = PreviewTranscriptItem.update(
      .toolCallUpdate(
        ToolCallUpdate(
          toolCallId: ToolCallId(rawValue: "section-columns"),
          content: .value([.content(Content(content: .text(TextContent(text: "error: 1 test failed"))))]),
          kind: .value(.execute),
          rawInput: .value(.object(["command": .string(command)])),
          rawOutput: .value(.object(["exitCode": .number(Double(exitCode))])),
          status: .value(.failed),
          title: .value(command))))
    let session = SessionModel.preview(transcript: [
      .user("Run the tests."),
      .thought("The tests are in one module."),
      call,
    ])
    let view = ConversationView(session: session)
      .environment(\.expandedBlocksStore, ExpandedBlocksStore(defaultExpanded: { $0.object is ToolCallEntry }))
    return await ControlProbe.host(view, size: size) { hosting in
      var frames: [String: [CGRect]] = [:]
      for node in accessibilityNodes(of: hosting).flatMap({ accessibilitySubtree(of: $0) }) {
        if let id = accessibilityIdentifier(of: node), let frame = accessibilityFrame(of: node) {
          frames[id, default: []].append(frame)
        }
      }
      return frames
    }
  }

  /// The frames of the elements whose identifier has `suffix`.
  static func all(endingWith suffix: String, in frames: [String: [CGRect]], count: Int) throws -> [CGRect] {
    let matches = frames.filter { $0.key.hasSuffix(suffix) }.flatMap(\.value)
    try #require(matches.count == count, "\(suffix): \(matches)")
    return matches
  }

  /// The frame of the one element whose identifier has `suffix`.
  static func one(endingWith suffix: String, in frames: [String: [CGRect]]) throws -> CGRect {
    try #require(try all(endingWith: suffix, in: frames, count: 1).first)
  }

  /// The frame of the header button of the call: from the symbol column to
  /// the status column of the header line.
  static func header(in frames: [String: [CGRect]]) throws -> CGRect {
    try one(endingWith: ToolCallView.toggleSuffix, in: frames.filter { $0.key.hasPrefix(ToolCallView.identifierPrefix) })
  }

  /// A production change that fails this test: a section is a box in the
  /// card of the call, or the header of a section has no symbol column, so
  /// the title of a section starts at another x than the title of the call.
  @Test func theTitleOfEachSectionStartsAtTheTitleXOfTheRows() async throws {
    let frames = await Self.frames()
    let role = try Self.one(endingWith: MessageHeader.roleIdentifier, in: frames)
    let header = try Self.header(in: frames)
    let titles =
      try Self.all(endingWith: CodeBlockView.titleIdentifier, in: frames, count: 2)
      + [try Self.one(endingWith: CommandOutputView.titleIdentifier, in: frames)]

    // The title of a row stands one symbol column and one space after the
    // leading edge of its header line.
    #expect(abs(role.minX - (header.minX + Self.columnStep)) <= Self.tolerance, "role \(role) header \(header)")
    for title in titles {
      #expect(abs(title.minX - role.minX) <= Self.tolerance, "title \(title) role \(role)")
    }
  }

  /// A production change that fails this test: the Copy button of a section
  /// stands in the status column, or in a box that is narrower than the
  /// card, so it does not stand below the chevron of the rows.
  @Test func theCopyButtonOfEachSectionStandsInTheActionColumnOfTheRows() async throws {
    let frames = await Self.frames()
    let chevron = try Self.one(
      endingWith: ReasoningView.toggleSuffix, in: frames.filter { $0.key.hasPrefix(ReasoningView.identifierPrefix) })
    let header = try Self.header(in: frames)
    let copies =
      try Self.all(endingWith: CodeBlockView.copyIdentifier, in: frames, count: 2)
      + [try Self.one(endingWith: CommandOutputView.copyIdentifier, in: frames)]
    let actionColumn = header.maxX - Self.columnStep - EditorStyle.defaultSymbolColumnWidth / 2

    #expect(abs(chevron.midX - actionColumn) <= Self.tolerance, "chevron \(chevron) header \(header)")
    for copy in copies {
      #expect(abs(copy.midX - actionColumn) <= Self.tolerance, "copy \(copy) header \(header)")
    }
  }

  /// A production change that fails this test: the exit status of the
  /// command output stands before its Copy button, or in a box that is
  /// narrower than the card, so it does not stand below the status of the
  /// rows.
  @Test func theExitStatusOfTheCommandOutputStandsInTheStatusColumnOfTheRows() async throws {
    let frames = await Self.frames()
    let sent = try Self.one(endingWith: "-send-state", in: frames)
    let header = try Self.header(in: frames)
    let exit = try Self.one(endingWith: CommandOutputView.footerIdentifier, in: frames)
    let statusColumn = header.maxX - EditorStyle.defaultSymbolColumnWidth / 2

    #expect(abs(sent.midX - statusColumn) <= Self.tolerance, "sent \(sent) header \(header)")
    #expect(abs(exit.midX - statusColumn) <= Self.tolerance, "exit \(exit) header \(header)")
  }

  /// A production change that fails this test: the section of the command
  /// output drops the number of a failed exit, or puts it after the Copy
  /// button.
  @Test func theExitCodeOfAFailureStandsBeforeTheCopyButton() async throws {
    let frames = await Self.frames()
    let code = try Self.one(endingWith: CommandOutputView.exitCodeIdentifier, in: frames)
    let copy = try Self.one(endingWith: CommandOutputView.copyIdentifier, in: frames)

    #expect(code.maxX <= copy.minX + Self.tolerance, "code \(code) copy \(copy)")
    #expect(abs(code.midY - copy.midY) <= Self.tolerance, "code \(code) copy \(copy)")
  }

  /// A production change that fails this test: the section of the command
  /// output shows the command a second time, below the header of the call
  /// that shows it.
  @Test func theSectionOfTheCommandOutputDoesNotRepeatTheCommand() async throws {
    let labels = await ControlProbe.host(
      ConversationView(
        session: SessionModel.preview(transcript: [
          .update(
            .toolCallUpdate(
              ToolCallUpdate(
                toolCallId: ToolCallId(rawValue: "section-title"),
                content: .value([.content(Content(content: .text(TextContent(text: "ok"))))]),
                kind: .value(.execute),
                rawInput: .value(.object(["command": .string(Self.command)])),
                status: .value(.completed),
                title: .value(Self.command))))
        ])
      )
      .environment(\.expandedBlocksStore, ExpandedBlocksStore(defaultExpanded: { $0.object is ToolCallEntry })),
      size: Self.size
    ) { hosting in
      accessibilityNodes(of: hosting).flatMap { accessibilitySubtree(of: $0) }
        .filter { accessibilityIdentifier(of: $0) == CommandOutputView.titleIdentifier }
        .compactMap { accessibilityLabel(of: $0) ?? accessibilityValue(of: $0) }
    }

    #expect(labels == [CommandOutputView.untitledTitle])
  }
}
