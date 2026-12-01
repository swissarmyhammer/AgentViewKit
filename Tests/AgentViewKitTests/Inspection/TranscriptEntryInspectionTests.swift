import EditorDiff
import EditorSwiftUI
import EditorText
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient
import Testing

@testable import AgentViewKit
@testable import EditorInspector

/// Checks the fields of the inspections of the transcript entries, with no
/// view: the groups and the fields in their order, the kind of each row, the
/// rows that show for an entry, and the last row, the ACP ID.
@Suite @MainActor struct TranscriptEntryInspectionTests {
  /// The locale of the texts of the tests.
  nonisolated static let locale = Locale(identifier: "en_US")

  /// The id of the tool call of the tests.
  static let toolCallID = "call_1"

  /// The id of the messages of the tests.
  static let messageID = "msg_1"

  /// A git patch that EditorKit can read: one line removed from `a.swift`.
  static let patch = """
    diff --git a/a.swift b/a.swift
    --- a/a.swift
    +++ b/a.swift
    @@ -1,2 +1,1 @@
     let a = 1
    -let a = 2

    """

  /// The scheme ids of the fields of `inspection`, as `<group>.<field>`, in
  /// order.
  ///
  /// - Parameter inspection: The inspection of a model.
  /// - Returns: The ids.
  private static func layout<Object>(of inspection: Inspection<Object>) -> [String] {
    inspection.groups.flatMap { group in group.fields.map { "\(group.key).\($0.key)" } }
  }

  /// The scheme ids of the fields that show for `object`, as
  /// `<group>.<field>`, in order.
  ///
  /// - Parameters:
  ///   - object: The inspected object.
  ///   - inspection: The inspection of its type.
  /// - Returns: The ids.
  private static func shown<Object>(for object: Object, in inspection: Inspection<Object>) -> [String] {
    inspection.groups.flatMap { group in
      group.fields.filter { $0.isVisible(object) }.map { "\(group.key).\($0.key)" }
    }
  }

  /// The kind of the field with the id `id` (`<group>.<field>`).
  ///
  /// - Parameters:
  ///   - id: The scheme id of the field.
  ///   - inspection: The inspection of a model.
  /// - Returns: The kind, or `nil` when the inspection has no such field.
  private static func kind<Object>(of id: String, in inspection: Inspection<Object>) -> InspectorFieldKind? {
    field(id, in: inspection)?.kind
  }

  /// The label of the field with the id `id` (`<group>.<field>`).
  ///
  /// - Parameters:
  ///   - id: The scheme id of the field.
  ///   - inspection: The inspection of a model.
  /// - Returns: The label in the current language, or `nil` when the
  ///   inspection has no such field.
  private static func label<Object>(of id: String, in inspection: Inspection<Object>) -> String? {
    field(id, in: inspection)?.label
  }

  /// The field with the id `id` (`<group>.<field>`).
  ///
  /// - Parameters:
  ///   - id: The scheme id of the field.
  ///   - inspection: The inspection of a model.
  /// - Returns: The field, or `nil` when the inspection has no such field.
  private static func field<Object>(_ id: String, in inspection: Inspection<Object>) -> AnyField<Object>? {
    inspection.groups.lazy.flatMap { group in group.fields.map { ("\(group.key).\($0.key)", $0) } }
      .first { $0.0 == id }?.1
  }

  /// The entry of one whole session update.
  ///
  /// - Parameters:
  ///   - json: The JSON text of the update.
  ///   - type: The class of the entry.
  /// - Returns: The entry.
  private static func entry<Entry: AnyObject>(_ json: String, as type: Entry.Type) throws -> Entry {
    try #require(PreviewFixtures.entry(try PreviewTranscriptItem.decodedUpdate(json), as: type))
  }

  /// A completed edit call with a raw input, a raw output, a text and a
  /// diff.
  private static func editCall() throws -> ToolCallEntry {
    let patchText = String(decoding: try JSONEncoder().encode(patch), as: UTF8.self)
    return try entry(
      #"""
      {"sessionUpdate": "tool_call_update", "toolCallId": "\#(toolCallID)", "title": "Edit a.swift", "kind": "edit",
       "status": "completed", "rawInput": {"path": "/p/a.swift"}, "rawOutput": {"ok": true},
       "content": [{"type": "content", "content": {"type": "text", "text": "Removed the second a."}},
        {"type": "diff", "changes": [{"operation": "modify", "path": "/p/a.swift"}],
         "patch": {"format": "git_patch", "text": \#(patchText)}}]}
      """#, as: ToolCallEntry.self)
  }

  /// A tool call with no input, no output and no content.
  private static func bareCall() throws -> ToolCallEntry {
    try entry(
      #"{"sessionUpdate": "tool_call_update", "toolCallId": "\#(toolCallID)", "title": "Read", "kind": "read"}"#,
      as: ToolCallEntry.self)
  }

  /// An agent message whose `_meta` has the turn usage `usage`.
  ///
  /// - Parameter usage: The JSON text of the usage object, or `nil` for a
  ///   message with no usage.
  /// - Returns: The entry.
  private static func agentMessage(usage: String?) throws -> AgentMessageEntry {
    let meta = usage.map { #""_meta": {"sah/turnUsage": \#($0)}, "# } ?? ""
    return try entry(
      #"""
      {\#(meta)"sessionUpdate": "agent_message", "messageId": "\#(messageID)",
       "content": [{"type": "text", "text": "**Done.**"}]}
      """#, as: AgentMessageEntry.self)
  }

  /// The full usage object of the coordinator contract.
  static let fullUsage = """
    {"model": "mlx-community/Qwen3.8-27B-8bit", "slot": "standard", "effort": "xhigh", "inputTokens": 1834,
     "cachedTokens": 1200, "outputTokens": 500, "firstTokenMs": 640, "decodeMs": 10000, "durationMs": 10380}
    """

  // MARK: - Tool call

  @Test func aToolCallHasItsFactsThenItsInputThenItsOutputThenItsTimesThenItsID() {
    #expect(
      Self.layout(of: ToolCallEntry.inspection) == [
        "tool-call.title", "tool-call.tool", "tool-call.kind", "tool-call.status", "tool-call.background",
        "tool-call.locations", "input.raw-input", "output.changes", "output.content", "output.raw-output",
        "time.started", "time.ended", "time.duration", "identity.acp-id",
      ])
  }

  @Test(arguments: ["input.raw-input", "output.changes", "output.content", "output.raw-output"])
  func eachInputAndOutputRowOfAToolCallIsAPreview(id: String) {
    #expect(Self.kind(of: id, in: ToolCallEntry.inspection) == .preview)
  }

  /// A production change that fails this test: the Background row is a
  /// read-only switch again, and not a text.
  @Test func theBackgroundRowOfAToolCallIsAText() {
    #expect(Self.kind(of: "tool-call.background", in: ToolCallEntry.inspection) == .text)
  }

  @Test func aCallWithNoInputNoOutputAndNoContentShowsNoInputOrOutputRow() throws {
    let call = InspectedClientModel(try Self.bareCall())

    let shown = Self.shown(for: call, in: ToolCallEntry.inspection)

    #expect(!shown.contains { $0.hasPrefix("input.") || $0.hasPrefix("output.") })
  }

  @Test func aCallWithAnInputAnOutputATextAndADiffShowsEachInputAndOutputRow() throws {
    let call = InspectedClientModel(try Self.editCall())

    let shown = Self.shown(for: call, in: ToolCallEntry.inspection)

    #expect(
      shown.filter { $0.hasPrefix("input.") || $0.hasPrefix("output.") } == [
        "input.raw-input", "output.changes", "output.content", "output.raw-output",
      ])
  }

  @Test func theRawInputIsPrettyPrintedJSONCode() throws {
    let call = try Self.editCall()

    #expect(
      InspectionPreview.json(call.rawInput) == .code("{\n  \"path\" : \"/p/a.swift\"\n}", language: .json))
  }

  /// The group name (Input or Output) is the title of a raw JSON section.
  /// The row label names the form of the value, so it does not repeat the
  /// title, as "Raw Input" under "Input" did.
  @Test(arguments: ["input.raw-input", "output.raw-output"])
  func theRawRowOfAToolCallIsLabelledJSON(id: String) {
    #expect(Self.label(of: id, in: ToolCallEntry.inspection) == "JSON")
  }

  /// The raw JSON of a call has the grammar that a JSON code block of the
  /// chat has, so the preview and the chat block use the same syntax colors
  /// of the theme of the environment.
  @Test func theRawInputHasTheGrammarOfAJSONCodeBlockOfTheChat() throws {
    let call = try Self.editCall()

    guard case .code(_, let language) = InspectionPreview.json(call.rawInput) else {
      Issue.record("The raw input is not a code preview.")
      return
    }
    #expect(CodeBlockView.grammar(of: "json") == language.map { .treeSitter($0) })
  }

  @Test func theChangesOfACallAreTheDiffOfItsPatch() throws {
    let call = try Self.editCall()

    #expect(InspectionPreview.changes(of: call) == .diff(try UnifiedDiff.parse(Self.patch)))
  }

  @Test func theTextOfAnEditCallIsMarkdown() throws {
    let call = try Self.editCall()

    #expect(InspectionPreview.content(of: call) == .markdown("Removed the second a."))
  }

  @Test func theTextOfACommandIsPlainText() throws {
    let call = try Self.entry(
      #"""
      {"sessionUpdate": "tool_call_update", "toolCallId": "c2", "title": "Run ls", "kind": "execute",
       "content": [{"type": "content", "content": {"type": "text", "text": "a.swift"}}]}
      """#, as: ToolCallEntry.self)

    #expect(InspectionPreview.content(of: call) == .text("a.swift"))
  }

  @Test func aCallWithNoContentHasNoChangesAndNoText() throws {
    let call = try Self.bareCall()

    #expect([InspectionPreview.changes(of: call), InspectionPreview.content(of: call)] == [nil, nil])
  }

  /// The readable name of each tool kind that ACP names, in the English of
  /// the String Catalog.
  nonisolated static let kindNames: [(ToolKind, String)] = [
    (.read, "Read"), (.edit, "Edit"), (.delete, "Delete"), (.move, "Move"), (.search, "Search"),
    (.execute, "Execute"), (.think, "Think"), (.fetch, "Fetch"), (.switchMode, "Switch Mode"), (.other, "Other"),
  ]

  /// A production change that fails this test: the Kind row shows the wire
  /// value of a kind, such as `execute` or `switch_mode`.
  @Test(arguments: kindNames)
  func theKindOfACallIsTheReadableNameOfItsKind(kind: ToolKind, name: String) {
    #expect(InspectionText.kind(kind, locale: Self.locale) == name)
  }

  /// A production change that fails this test: a kind that the kit does not
  /// know shows no text, so the Kind row is empty.
  @Test func aKindThatTheKitDoesNotKnowIsItsWireValue() {
    #expect(InspectionText.kind(.unknown("x_deploy"), locale: Self.locale) == "x_deploy")
  }

  // MARK: - The fact rows of a tool call

  /// A tool call with the JSON members `members` after its id.
  ///
  /// - Parameter members: The JSON text of the members, such as
  ///   `"title": "Read"`.
  /// - Returns: The inspected call.
  private static func call(_ members: String) throws -> InspectedClientModel<ToolCallEntry> {
    InspectedClientModel(
      try entry(
        #"{"sessionUpdate": "tool_call_update", "toolCallId": "\#(toolCallID)", \#(members)}"#,
        as: ToolCallEntry.self))
  }

  /// The rows of the first group of a tool call that show for `call`.
  ///
  /// - Parameter call: The inspected call.
  /// - Returns: The ids of the rows, as `tool-call.<field>`.
  private static func shownFacts(of call: InspectedClientModel<ToolCallEntry>) -> [String] {
    shown(for: call, in: ToolCallEntry.inspection).filter { $0.hasPrefix("tool-call.") }
  }

  /// A production change that fails this test: the Tool row shows the
  /// title a second time.
  @Test func aCallWhoseTitleIsItsToolNameShowsNoToolRow() throws {
    let call = try Self.call(#""title": "runCode", "name": "runCode""#)

    #expect(!Self.shownFacts(of: call).contains("tool-call.tool"))
  }

  /// A production change that fails this test: the Tool row never shows.
  @Test func aCallWhoseTitleIsNotItsToolNameShowsTheToolRow() throws {
    let call = try Self.call(#""title": "Edit a.swift", "name": "edit""#)

    #expect(Self.shownFacts(of: call).contains("tool-call.tool"))
  }

  /// A production change that fails this test: a row of an inspection of a
  /// transcript entry is a read-only switch.
  @Test func noInspectionOfATranscriptEntryHasASwitch() {
    let kinds =
      Self.kinds(of: ToolCallEntry.inspection) + Self.kinds(of: TerminalEntry.inspection)
      + Self.kinds(of: UserMessageEntry.inspection) + Self.kinds(of: AgentMessageEntry.inspection)
      + Self.kinds(of: ThoughtEntry.inspection) + Self.kinds(of: SessionMessageEntry.inspection)
      + Self.kinds(of: PlanTranscriptEntry.inspection) + Self.kinds(of: CompactionEntry.inspection)
      + Self.kinds(of: ErrorEntry.inspection) + Self.kinds(of: UnknownEntry.inspection)

    #expect(!kinds.contains(.toggle))
  }

  /// The kinds of all the fields of `inspection`, in order.
  ///
  /// - Parameter inspection: The inspection of a model.
  /// - Returns: The kinds.
  private static func kinds<Object>(of inspection: Inspection<Object>) -> [InspectorFieldKind] {
    inspection.groups.flatMap { group in group.fields.map(\.kind) }
  }

  /// A production change that fails this test: the Background row shows for
  /// a call that is not a background run.
  @Test func aCallThatIsNotABackgroundRunShowsNoBackgroundRow() throws {
    let call = try Self.call(#""title": "Read""#)

    #expect(!Self.shownFacts(of: call).contains("tool-call.background"))
  }

  /// A production change that fails this test: the Background row does not
  /// show for a background run.
  @Test func aBackgroundRunShowsTheBackgroundRow() throws {
    let call = try Self.call(#""title": "Deploy", "_meta": {"sah": {"backgroundRun": {"completionToken": "t1"}}}"#)

    #expect(Self.shownFacts(of: call).contains("tool-call.background"))
  }

  /// A production change that fails this test: the Background row shows a
  /// text other than "Yes" for a background run.
  @Test func theBackgroundTextOfABackgroundRunIsYes() {
    #expect(InspectionText.background(of: "t1", locale: Self.locale) == "Yes")
  }

  /// A production change that fails this test: a call that is not a
  /// background run has a Background text.
  @Test func aCallThatIsNotABackgroundRunHasNoBackgroundText() {
    #expect(InspectionText.background(of: nil, locale: Self.locale) == nil)
  }

  /// A production change that fails this test: the Locations row shows a
  /// dash for a call with no location.
  @Test func aCallWithNoLocationShowsNoLocationsRow() throws {
    let call = try Self.call(#""title": "Read""#)

    #expect(!Self.shownFacts(of: call).contains("tool-call.locations"))
  }

  /// A production change that fails this test: the Locations row does not
  /// show for a call with a location.
  @Test func aCallWithALocationShowsTheLocationsRow() throws {
    let call = try Self.call(#""title": "Read", "locations": [{"path": "/p/a.swift"}]"#)

    #expect(Self.shownFacts(of: call).contains("tool-call.locations"))
  }

  // MARK: - The ACP ID

  /// A production change that fails this test: the ACP ID row is a plain
  /// text row, as a main fact is.
  @Test func theACPIDRowOfEachInspectionIsAPreview() {
    let kinds = [
      Self.kind(of: "identity.acp-id", in: ToolCallEntry.inspection),
      Self.kind(of: "identity.acp-id", in: UserMessageEntry.inspection),
      Self.kind(of: "identity.acp-id", in: AgentMessageEntry.inspection),
      Self.kind(of: "identity.acp-id", in: ThoughtEntry.inspection),
      Self.kind(of: "identity.acp-id", in: SessionMessageEntry.inspection),
      Self.kind(of: "identity.acp-id", in: PlanTranscriptEntry.inspection),
      Self.kind(of: "identity.acp-id", in: TerminalEntry.inspection),
      Self.kind(of: "identity.acp-id", in: CompactionEntry.inspection),
    ]

    #expect(kinds == Array(repeating: .preview, count: kinds.count))
  }

  /// A production change that fails this test: the ACP id shows in the
  /// font of a main fact, and not as monospaced code.
  @Test func theACPIDIsMonospacedCode() {
    #expect(InspectionField.identifierPreview(of: Self.toolCallID) == .code(Self.toolCallID, language: nil))
  }

  @Test func theACPIDIsTheLastFieldOfEachInspection() {
    let lasts = [
      Self.layout(of: ToolCallEntry.inspection).last, Self.layout(of: UserMessageEntry.inspection).last,
      Self.layout(of: AgentMessageEntry.inspection).last, Self.layout(of: ThoughtEntry.inspection).last,
      Self.layout(of: SessionMessageEntry.inspection).last, Self.layout(of: PlanTranscriptEntry.inspection).last,
      Self.layout(of: TerminalEntry.inspection).last, Self.layout(of: CompactionEntry.inspection).last,
    ]

    #expect(lasts == Array(repeating: "identity.acp-id", count: lasts.count))
  }

  @Test func theACPIDOfAToolCallIsItsToolCallID() throws {
    let call = try Self.bareCall()

    #expect(call.wireID?.acpID == Self.toolCallID)
  }

  @Test func theACPIDOfAMessageIsItsMessageID() throws {
    let message = try Self.agentMessage(usage: nil)

    #expect(message.wireID?.acpID == Self.messageID)
  }

  // MARK: - Messages

  @Test func anAgentMessageHasItsTextThenItsGenerationThenItsStartAndDurationThenItsID() {
    #expect(
      Self.layout(of: AgentMessageEntry.inspection) == [
        "message.text", "generation.model", "generation.slot", "generation.effort", "generation.tokens-in",
        "generation.cached-tokens", "generation.tokens-out", "generation.first-token", "generation.duration",
        "generation.tokens-s", "time.started", "time.duration", "identity.acp-id",
      ])
  }

  @Test func aThoughtHasItsTextThenItsStartAndDurationThenItsID() {
    #expect(
      Self.layout(of: ThoughtEntry.inspection) == [
        "message.text", "time.started", "time.duration", "identity.acp-id",
      ])
  }

  @Test func aUserMessageHasItsSourceItsStateItsAttachmentsAndItsTextThenItsSentTimeThenItsID() {
    #expect(
      Self.layout(of: UserMessageEntry.inspection) == [
        "message.from", "message.send-state", "message.attachments", "message.text", "time.sent",
        "identity.acp-id",
      ])
  }

  @Test(arguments: ["message.text"])
  func theTextOfEachMessageIsAPreview(id: String) {
    let kinds = [
      Self.kind(of: id, in: UserMessageEntry.inspection), Self.kind(of: id, in: AgentMessageEntry.inspection),
      Self.kind(of: id, in: ThoughtEntry.inspection), Self.kind(of: id, in: SessionMessageEntry.inspection),
    ]

    #expect(kinds == [.preview, .preview, .preview, .preview])
  }

  @Test func theTextOfAMessageIsMarkdown() throws {
    let message = try Self.agentMessage(usage: nil)

    #expect(InspectionPreview.markdown(of: message.content) == .markdown("**Done.**"))
  }

  @Test func theAttachmentsOfAUserMessageAreTheFilesOfItsLinks() throws {
    let message = try Self.entry(
      #"""
      {"sessionUpdate": "user_message", "messageId": "u1", "content": [{"type": "text", "text": "See"},
       {"type": "resource_link", "name": "a.swift", "uri": "file:///p/a.swift"},
       {"type": "resource_link", "name": "Site", "uri": "https://example.com"}]}
      """#, as: UserMessageEntry.self)

    #expect(InspectionPath.attachments(of: message.content) == [URL(filePath: "/p/a.swift")])
  }

  @Test func theSenderOfAUserMessageIsTheTitleOfItsSourceSession() throws {
    let message = try Self.entry(
      #"""
      {"_meta": {"sah": {"message": {"sender": {"kind": "session", "sessionId": "s1", "title": "Review"}}}},
       "sessionUpdate": "user_message", "messageId": "u1", "content": [{"type": "text", "text": "Hi"}]}
      """#, as: UserMessageEntry.self)

    #expect(InspectionText.sender(of: message.sahMessage) == "Review")
  }

  @Test func aUserMessageWithNoSourceShowsNoFromRow() throws {
    let message = InspectedClientModel(
      try Self.entry(
        #"{"sessionUpdate": "user_message", "messageId": "u1", "content": [{"type": "text", "text": "Hi"}]}"#,
        as: UserMessageEntry.self))

    #expect(!Self.shown(for: message, in: UserMessageEntry.inspection).contains("message.from"))
  }

  // MARK: - Generation

  @Test func anAgentMessageWithNoUsageShowsNoGenerationRow() throws {
    let message = InspectedClientModel(try Self.agentMessage(usage: nil))

    #expect(!Self.shown(for: message, in: AgentMessageEntry.inspection).contains { $0.hasPrefix("generation.") })
  }

  @Test func anAgentMessageWithTheFullUsageShowsEachGenerationRow() throws {
    let message = InspectedClientModel(try Self.agentMessage(usage: Self.fullUsage))

    #expect(
      Self.shown(for: message, in: AgentMessageEntry.inspection).filter { $0.hasPrefix("generation.") } == [
        "generation.model", "generation.slot", "generation.effort", "generation.tokens-in",
        "generation.cached-tokens", "generation.tokens-out", "generation.first-token", "generation.duration",
        "generation.tokens-s",
      ])
  }

  @Test func anAgentMessageWithAPartOfTheUsageShowsOnlyThoseRows() throws {
    let message = InspectedClientModel(try Self.agentMessage(usage: #"{"model": "m", "outputTokens": 12}"#))

    #expect(
      Self.shown(for: message, in: AgentMessageEntry.inspection).filter { $0.hasPrefix("generation.") } == [
        "generation.model", "generation.tokens-out",
      ])
  }

  // MARK: - Plan

  @Test func aPlanHasItsProgressThenItsStepsThenItsTimesThenItsID() {
    #expect(
      Self.layout(of: PlanTranscriptEntry.inspection) == [
        "plan.progress", "plan.steps", "time.started", "time.ended", "time.duration", "identity.acp-id",
      ])
  }

  @Test func theProgressOfAPlanIsItsCompletedStepsOfAllItsSteps() {
    let steps = [
      PlanEntry(content: "Read", priority: .high, status: .completed),
      PlanEntry(content: "Write", priority: .high, status: .inProgress),
      PlanEntry(content: "Test", priority: .low, status: .pending),
    ]

    #expect(InspectionText.progress(of: steps, locale: Locale(identifier: "en_US")) == "1 of 3")
  }

  /// A production change that fails this test: the steps of a plan show in
  /// one text field, and not one row for each step.
  @Test func theStepsOfAPlanAreAList() {
    #expect(Self.kind(of: "plan.steps", in: PlanTranscriptEntry.inspection) == .list)
  }

  /// A production change that fails this test: a step row does not show
  /// the status or the priority of its step.
  @Test func eachStepOfAPlanShowsItsStatusAndItsPriority() {
    let steps = [
      PlanEntry(content: "Write the tests", priority: .high, status: .inProgress),
      PlanEntry(content: "Ship", priority: .low, status: .pending),
    ]

    #expect(
      InspectionText.steps(of: steps, locale: Self.locale) == [
        "In progress, High priority: Write the tests", "Pending, Low priority: Ship",
      ])
  }

  // MARK: - Error

  /// The error entry of a session with the error data `data`.
  ///
  /// - Parameter data: The JSON data of the error, or `nil` for an error
  ///   with no data.
  /// - Returns: The entry.
  private static func error(data: JSONValue?) throws -> ErrorEntry {
    let session = SessionModel.preview()
    session.appendError(code: .internalError, message: "The tool did not start.", data: data)
    return try #require(PreviewFixtures.firstEntry(in: session, as: ErrorEntry.self))
  }

  /// The JSON data of the errors of the tests.
  nonisolated static let errorData = JSONValue.object(["path": .string("/p/a.swift")])

  /// A production change that fails this test: the Error inspection has no
  /// Data row, or the row is not after the message.
  @Test func anErrorHasItsCodeItsMessageAndItsDataThenItsTimes() {
    #expect(
      Self.layout(of: ErrorEntry.inspection) == [
        "error.code", "error.message", "error.data", "time.started", "time.ended", "time.duration",
      ])
  }

  /// A production change that fails this test: the Data row is a text, and
  /// not a preview of code.
  @Test func theDataRowOfAnErrorIsAPreview() {
    #expect(Self.kind(of: "error.data", in: ErrorEntry.inspection) == .preview)
  }

  /// A production change that fails this test: the Data row shows for an
  /// error with no data, or does not show for an error with data.
  ///
  /// - Parameters:
  ///   - data: The JSON data of the error, or `nil` for an error with no
  ///     data.
  ///   - shows: `true` when the Data row must show.
  @Test(arguments: [(nil, false), (errorData, true)] as [(JSONValue?, Bool)])
  func theDataRowOfAnErrorShowsOnlyWhenTheErrorHasData(data: JSONValue?, shows: Bool) throws {
    let error = InspectedClientModel(try Self.error(data: data))

    #expect(Self.shown(for: error, in: ErrorEntry.inspection).contains("error.data") == shows)
  }

  /// A production change that fails this test: the data of an error shows
  /// as one line of text, and not as JSON code.
  @Test func theDataOfAnErrorIsPrettyPrintedJSONCode() throws {
    let error = try Self.error(data: Self.errorData)

    #expect(InspectionPreview.data(of: error) == .code("{\n  \"path\" : \"/p/a.swift\"\n}", language: .json))
  }
}
