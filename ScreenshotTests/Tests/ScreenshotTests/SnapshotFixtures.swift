import AgentViewKitTestSupport
import EditorStyle
import EditorSwiftUI
import FoundationModelsACP
import FoundationModelsACPClient
import SwiftUI
import Testing

@testable import AgentViewKit

/// The fixed data of the snapshot images (AVK-13).
///
/// Each session is a preview model (`SessionModel.preview`): it reads a
/// clock that never moves and the wall clock `SessionModel.previewDate`, so
/// each image shows the same times on each run.
enum SnapshotFixtures {
  /// The shell command of the code block in the thread: a test run of one
  /// module.
  static let shellCode = "swift test --filter CheckoutTests"

  /// The fenced code block of ``shellCode`` in Markdown.
  static let shellFence = "```shell\n\(shellCode)\n```"

  /// The text of the agent message with the code block.
  static let agentMessage = """
    Give `swift test` a **filter** with the name of the test target:

    \(shellFence)

    The filter matches the name of each test class of the module.
    """

  /// The id of the response of the image of a response with a code block.
  static let responseID = "snapshot-response"

  /// The text of the image of a response with a code block: prose, one
  /// Swift fence, and prose.
  static let swiftResponse = """
    The function adds the two values and gives the sum:

    ```swift
    func add(_ a: Int, _ b: Int) -> Int {
      a + b
    }
    ```

    Call it with two integers, such as `add(2, 3)`.
    """

  /// The command of the terminal image: the short status of a working tree.
  static let terminalCommand = "git status --short"

  /// The output of ``terminalCommand``: a changed file and a new file.
  static let terminalOutput = " M README.md\n?? Docs/setup.md"

  /// The width of the image of the thread, the composer and the elicitation
  /// form, in points.
  static let wideWidth = FailedTurnFixtures.threadWidth

  /// The width of the image of a card, a banner, the code block and the
  /// terminal output, in points.
  nonisolated static let narrowWidth: CGFloat = 420

  /// The height of the image of the composer, in points.
  static let composerHeight: CGFloat = 140

  /// The height of the image of a card or a banner, in points.
  static let cardHeight: CGFloat = 220

  /// The height of the image of a banner of one line, in points.
  static let bannerHeight: CGFloat = 90

  /// The height of the image of the title lines of the bars, in points.
  static let titleLineBarsHeight: CGFloat = 640

  /// The height of the image of the code block, in points.
  static let codeBlockHeight: CGFloat = 150

  /// The height of the image of a response with a code block, in points.
  static let responseHeight: CGFloat = 260

  /// The height of the image of the terminal output, in points.
  static let terminalHeight: CGFloat = 200

  /// The height of the image of the command output, in points.
  static let commandOutputHeight: CGFloat = 220

  /// The height of the image of the elicitation form, in points.
  static let elicitationHeight: CGFloat = 620

  /// The height of the image of a diff, in points: the file chips and the
  /// EditorKit preview of the selected file at the full height of its
  /// content, with room below it.
  static let diffHeight: CGFloat = 340

  /// The size of the image of a diff, in points.
  static let diffSize = CGSize(width: narrowWidth, height: diffHeight)

  /// A patch whose hunk header EditorKit cannot read, for the failure of the
  /// diff preview.
  static let unreadablePatch = "--- a/App.swift\n+++ b/App.swift\n@@ nothing @@\n+line\n"

  /// The size of the image of the thread, in points.
  static let threadSize = FailedTurnFixtures.threadSize

  /// The size of the image of the composer, in points.
  static let composerSize = CGSize(width: wideWidth, height: composerHeight)

  /// The size of the image of a card or a banner, in points.
  static let cardSize = CGSize(width: narrowWidth, height: cardHeight)

  /// The size of the image of the title lines of the bars, in points.
  static let titleLineBarsSize = CGSize(width: narrowWidth, height: titleLineBarsHeight)

  /// The size of the image of a banner of one line, in points.
  static let bannerSize = CGSize(width: narrowWidth, height: bannerHeight)

  /// The size of the image of the code block, in points.
  static let codeBlockSize = CGSize(width: narrowWidth, height: codeBlockHeight)

  /// The size of the image of a response with a code block, in points.
  static let responseSize = CGSize(width: narrowWidth, height: responseHeight)

  /// The size of the image of the terminal output, in points.
  static let terminalSize = CGSize(width: narrowWidth, height: terminalHeight)

  /// The size of the image of the command output, in points.
  static let commandOutputSize = CGSize(width: narrowWidth, height: commandOutputHeight)

  /// The size of the image of the elicitation form, in points.
  static let elicitationSize = CGSize(width: wideWidth, height: elicitationHeight)

  /// The width of the image of the attachment inspector, in points: about
  /// the width of an inspector column.
  static let inspectorWidth: CGFloat = 320

  /// The height of the image of the attachment inspector, in points. The
  /// grouped form of the inspector fits in it with no scroll.
  static let inspectorHeight: CGFloat = 440

  /// The size of the image of the attachment inspector, in points.
  static let inspectorSize = CGSize(width: inspectorWidth, height: inspectorHeight)

  /// The name of the file that the attachment inspector shows.
  static let inspectorFileName = "answer.swift"

  /// The name of the second file of the inspector of two files: a file of
  /// another type, so the preview of its block differs from the first.
  static let secondInspectorFileName = "notes.md"

  /// A session with a user message, an agent message with a code block, a
  /// tool call that completed, and a last agent message.
  static var threadSession: SessionModel {
    SessionModel.preview(transcript: [
      .user("How do I run only the tests of the checkout module?"),
      .agent(agentMessage),
      .toolCall(title: "Run \(shellCode)", kind: .execute, status: .completed),
      .agent("The 18 tests of the checkout module pass."),
    ])
  }

  /// The size of the image of ``statusRowsSession`` with each tool call
  /// collapsed: room for each row and the bars of the thread.
  static let statusRowsSize = CGSize(width: narrowWidth, height: 1100)

  /// The size of the image of ``statusRowsSession`` with each tool call
  /// expanded: room for each row, the expanded outputs and the bars of the
  /// thread, so the thread does not scroll.
  static let statusRowsExpandedSize = CGSize(width: narrowWidth, height: 2000)

  /// The exit code of the failed command of ``statusRowsSession``.
  static let statusRowsFailureExitCode = 1

  /// A session with each kind of row: a user message, a thought, a tool
  /// call, three command outputs (exit 0, exit 1, and a command that runs),
  /// a terminal, an agent message, a plan, a compaction and an error, one
  /// after another. Each status is a symbol at the trailing edge of the
  /// header line of its row or of its block: the sent state of the user
  /// message, the status of each tool call, and the exit status of each
  /// output (the symbol and the number of a failure). The agent message
  /// holds a shell code block (``statusRowsCodeBlock``), so the image shows
  /// a code block in the chrome of the terminal: the same edges, header and
  /// trailing icon column.
  static var statusRowsSession: SessionModel {
    SessionModel.preview(transcript: [
      .user("Why does the checkout build fail?"),
      .thought("The error names the parser. I read the parser first."),
      .toolCall(title: "Read Parser.swift", kind: .read, status: .completed),
      executeCall(id: "status-build", output: "Build complete!", exitCode: 0, status: .completed),
      executeCall(
        id: "status-test", output: "error: 1 test failed", exitCode: statusRowsFailureExitCode, status: .failed),
      executeCall(id: "status-lint", output: "Linting 12 files...", exitCode: nil, status: .inProgress),
      .terminal(command: terminalCommand, output: terminalOutput, exitCode: 0),
      .toolCall(title: statusRowsServerCallTitle, kind: .search, status: .pending),
      .agent("The parser fails on an empty line. I fix it next.\n\n\(statusRowsCodeBlock)"),
      .plan(statusRowsPlan),
      .update(
        .compactionUpdate(
          CompactionUpdate(
            compactionId: CompactionId(rawValue: "status-compaction"), status: .completed,
            summary: .value([.text(TextContent(text: "The user asked why the build fails. The agent read the parser."))])
          ))),
      .error(code: .internalError, message: "The agent stopped before it sent an answer."),
    ])
  }

  /// The plan of ``statusRowsSession``: a step of each status, so the status
  /// column of the plan shows each status symbol. One step wraps.
  static let statusRowsPlan = [
    PlanEntry(content: "Read the parser", priority: .high, status: .completed),
    PlanEntry(
      content: "Change the parser so that an empty line gives no error, and add a test of that line",
      priority: .medium, status: .inProgress),
    PlanEntry(content: "Run the tests of the checkout module", priority: .low, status: .pending),
  ]

  /// The shell code block of the agent message of ``statusRowsSession``:
  /// the command of the terminal of the session.
  static let statusRowsCodeBlock = "```sh\n\(terminalCommand)\n```\n"

  /// The title of the call that waits for its MCP server.
  static let statusRowsServerCallTitle = "Search the docs"

  /// The MCP server status of each call of ``statusRowsSession``: the call
  /// titled ``statusRowsServerCallTitle`` waits for a connecting server.
  static let statusRowsServerStatus: ToolCallConnectionStateProvider = { entry in
    entry.title == statusRowsServerCallTitle ? .connecting : nil
  }

  /// The store of the expanded blocks of the image of
  /// ``statusRowsSession``: each tool call is expanded, so each command
  /// output shows.
  static var statusRowsExpandedBlocks: ExpandedBlocksStore {
    ExpandedBlocksStore(defaultExpanded: { $0.object is ToolCallEntry })
  }

  /// An execute call of ``shellCode`` with a text output.
  ///
  /// - Parameters:
  ///   - id: The tool call id.
  ///   - output: The output text.
  ///   - exitCode: The exit code in the raw output, or `nil` for none.
  ///   - status: The status of the call.
  /// - Returns: The item.
  static func executeCall(
    id: String, output: String, exitCode: Int?, status: ToolCallStatus
  ) -> PreviewTranscriptItem {
    .update(
      .toolCallUpdate(
        ToolCallUpdate(
          toolCallId: ToolCallId(rawValue: id),
          content: .value([.content(Content(content: .text(TextContent(text: output))))]),
          kind: .value(.execute),
          rawInput: .value(.object(["command": .string(shellCode)])),
          rawOutput: exitCode.map { .value(.object(["exitCode": .number(Double($0))])) } ?? .unchanged,
          status: .value(status),
          title: .value(shellCode))))
  }

  /// A session whose agent ended its turn: the accessory row of its
  /// composer shows the state line of the end of the turn.
  static var idleSession: SessionModel {
    SessionModel.preview(transcript: [.update(.stateUpdate(.idle(IdleStateUpdate(stopReason: .endTurn))))])
  }

  /// A session whose model refused to continue, with an error entry: the
  /// accessory row of its composer shows the failure line and the round Show
  /// Error button.
  static var failedSession: SessionModel {
    let session = SessionModel.preview(transcript: [
      .update(.usageUpdate(UsageUpdate(size: 200_000, used: 150_000))),
      .update(.stateUpdate(.idle(IdleStateUpdate(stopReason: .refusal)))),
    ])
    session.appendError(code: .internalError, message: "The model refused to continue.", data: nil)
    return session
  }

  /// A session whose agent runs.
  static var runningSession: SessionModel {
    SessionModel.preview(transcript: [.update(.stateUpdate(.running(RunningStateUpdate())))])
  }

  /// The height of the image of the completion list of the composer, in
  /// points: the height of the composer image, and above it the room of the
  /// tallest completion list of the editor, so the list of the commands of
  /// ``commandsSession`` fits above the field.
  static let completionListHeight =
    composerHeight + EditorKitPromptEditor.completionListMaximumHeight

  /// The size of the image of the completion list of the composer, in points.
  static let completionListSize = CGSize(width: wideWidth, height: completionListHeight)

  /// A session whose agent reports two slash commands: one that takes text,
  /// whose row shows the hint of its input as the detail, and one that takes
  /// no input, whose row shows no detail. The agent is idle with no stop
  /// reason, so the state banner shows "The agent is ready".
  static var commandsSession: SessionModel {
    SessionModel.preview(
      transcript: [.update(.stateUpdate(.idle(IdleStateUpdate())))],
      availableCommands: [
      .command(
        Command(
          description: "Compact the thread", name: "compact",
          input: .text(TextCommandInput(hint: "instructions")))),
      .command(Command(description: "Make a plan", name: "plan")),
    ])
  }

  /// The size of the image of the request deck in the bar, in points.
  static let requestDeckSize = CGSize(width: 320, height: 320)

  /// The deck of a code-built session model that holds one form elicitation,
  /// in a `FloatingGlassContainer`, as in the composer slot of
  /// ``AgentThreadView``.
  static var deckInBar: some View {
    FloatingGlassContainer(spacing: EditorStyle.default.spacing.s) {
      RequestDeck(session: .preview(pendingElicitations: [PreviewFixtures.formElicitation]))
    }
  }

  /// A code-built session model that holds one permission request, with one
  /// `allow_once` option and one `reject_once` option.
  static var permissionSession: SessionModel {
    SessionModel.preview(pendingPermissions: [
      RequestPermissionRequest(
        options: [
          PermissionOption(
            kind: .allowOnce, name: "Allow", optionId: PermissionOptionId(rawValue: "allow")),
          PermissionOption(
            kind: .rejectOnce, name: "Reject", optionId: PermissionOptionId(rawValue: "reject")),
        ],
        sessionId: SessionModel.previewSessionId,
        title: "Run the database migration?"
      )
    ])
  }

  /// The card of the one request of ``permissionSession``.
  ///
  /// - Returns: The card.
  /// - Throws: An issue when the session model holds no request.
  static func permissionCard() throws -> PermissionView {
    let session = permissionSession
    let request = try #require(session.pendingPermissions.first)
    return PermissionView(request: request, session: session)
  }

  /// The bars of each shape of the title line: a long title and a long
  /// explanation, a short title and a long explanation, only a title, each with
  /// a button, a long title with a button and a Dismiss button after it
  /// (KanbanViewKit ^k97m1gh), and the dismissible notice of a request that
  /// the agent withdrew.
  /// The stack spaces the bars as the top bar of a thread does.
  static var titleLineBars: some View {
    let style = EditorStyle.default
    let action = PreviewFixtures.statusAction(isEnabled: true)
    return VStack(spacing: style.tile.margin) {
      StatusBar(message: PreviewFixtures.longStatusMessage, action: action)
      StatusBar(message: PreviewFixtures.longExplanationStatusMessage, action: action)
      StatusBar(message: PreviewFixtures.titleOnlyStatusMessage, action: action)
      StatusBar(
        message: PreviewFixtures.longStatusMessage, action: action,
        dismiss: .makeDismiss(identifier: "gallery-status-dismiss", perform: {}))
      WithdrawnNoticeRow(notice: PreviewFixtures.withdrawnNotice, dismiss: {})
    }
    .padding(style.tile.margin)
  }

  /// The height of the image of the config and tool controls, in points.
  static let configControlsHeight: CGFloat = 360

  /// The size of the image of the config and tool controls, in points.
  static let configControlsSize = CGSize(width: narrowWidth, height: configControlsHeight)

  /// The tools of the image of the config and tool controls: one on and one
  /// off.
  static let controlTools = [
    ToolToggle(id: ToolToggleID("web-search"), name: "Web search", isEnabled: true),
    ToolToggle(id: ToolToggleID("terminal"), name: "Terminal", isEnabled: false),
  ]

  /// The single-value controls of the config views, built from EditorKit's
  /// `ChoiceField` and `ToggleField`: the segmented
  /// `PermissionModePicker`, the menu buttons of the menu styles of
  /// `ConfigOptionsView` and `ToolToggles`, and the controls that those
  /// menus hold, shown in the window because an image cannot open a menu.
  /// The stack spaces the controls with the tile margin.
  static var configControls: some View {
    let session = PreviewFixtures.configuredSession
    let margin = EditorStyle.default.tile.margin
    return VStack(alignment: .leading, spacing: margin) {
      PermissionModePicker(session: session)
      HStack(spacing: margin) {
        ConfigOptionsView(session: session, style: .menu)
        ToolToggles(tools: controlTools, style: .menu) { _, _ in }
      }
      ForEach(session.configOptions ?? [], id: \.configId) { option in
        ConfigOptionControl(option: option, session: session)
      }
      ForEach(controlTools) { tool in
        ToolToggleMenuItem(tool: tool) { _, _ in }
      }
    }
    .padding(margin)
  }

  /// A code-built session model that holds one warning notice with a
  /// description.
  static var noticeSession: SessionModel {
    let notice = Notice(
      severity: .warning, title: "The context is almost full",
      description: "The agent compacts the context before the next prompt.")
    return SessionModel.preview(transcript: [.update(.notice(notice))])
  }

  /// The thread of the `bottom-bar-buttons` images: the failed turn of
  /// ``FailedTurnFixtures/failedTurnSession(messageCount:)``, with the sign-in
  /// card of ``FailedTurnFixtures/signInConnection`` and the default composer.
  static var bottomBarThread: some View {
    AgentThreadView(
      session: FailedTurnFixtures.failedTurnSession(),
      connection: FailedTurnFixtures.signInConnection
    ) {
      DefaultThreadComposer()
    }
  }

  /// The default composer of the thread for `session`.
  ///
  /// The composer reads its session model from the environment, as in the
  /// composer slot of ``AgentThreadView``.
  ///
  /// - Parameter session: The session of the composer.
  /// - Returns: The composer.
  static func composer(for session: SessionModel) -> some View {
    DefaultThreadComposer().environment(\.sessionModel, session)
  }

  /// The index of the code block in the segments of ``agentMessage``: the
  /// segment after the first paragraph (``MarkdownCodeFences``).
  static let codeSegmentIndex = 1

  /// The model of the code block of the agent message of `session` with the
  /// code block, in `cache`.
  ///
  /// The thread makes the model in its first render pass. The message shows
  /// its code block in a ``CodeBlockView``, whose model is keyed by the id
  /// of the text block of the message and the index of the code segment
  /// (``ResponseView/segmentModelID(for:index:isCode:)``).
  ///
  /// - Parameters:
  ///   - cache: The cache that the thread uses.
  ///   - session: The session of ``threadSession``.
  /// - Returns: The model.
  /// - Throws: An issue when the session has no agent message with the code
  ///   block, or the cache has no model for its code block.
  static func codeMessageModel(in cache: CodeBlockModelCache, session: SessionModel) throws
    -> EditorModel
  {
    let entry = try #require(session.transcript.first(where: isCodeMessage))
    let id = ResponseView.segmentModelID(
      for: EntryContentView.blockID(entryID: entry.id.rowKey, index: 0), index: codeSegmentIndex,
      isCode: true)
    try #require(cache.contains(id))
    return cache.model(for: id, code: shellCode)
  }

  /// The model of the code block of ``swiftResponse`` in `cache`.
  ///
  /// The response makes the model in its first render pass.
  ///
  /// - Parameter cache: The cache that the response uses.
  /// - Returns: The model.
  /// - Throws: An issue when the cache has no model for the code block.
  static func responseCodeModel(in cache: CodeBlockModelCache) throws -> EditorModel {
    let id = ResponseView.segmentModelID(for: responseID, index: codeSegmentIndex, isCode: true)
    try #require(cache.contains(id))
    return cache.model(for: id, code: "")
  }

  /// Whether `entry` is the agent message with the code block.
  ///
  /// - Parameter entry: An entry of the transcript.
  /// - Returns: `true` when the entry is that message.
  private static func isCodeMessage(_ entry: TranscriptEntry) -> Bool {
    let blocks = (entry.object as? AgentMessageEntry)?.content ?? []
    return blocks.contains { block in
      if case .text(let text) = block { return text.text.contains(shellFence) }
      return false
    }
  }

  /// Waits for the end of the syntax parse of `model`.
  ///
  /// The parse runs off the main actor, and it ends for certain. The wait has
  /// no clock.
  ///
  /// - Parameter model: The model of a code block or of the text of a
  ///   message.
  static func waitForSyntax(of model: EditorModel) async {
    _ = await model.syntax?.ensureParsed(upTo: model.state.version)
  }
}
