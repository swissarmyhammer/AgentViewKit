import EditorInspector
import EditorSwiftUI
import Foundation
import FoundationModelsACP
import FoundationModelsACPClient

// The inspections of the transcript entries of FoundationModelsACPClient, so
// a host shows any entry in an EditorKit `InspectorView`
// (`InspectorView(entry)`, or `InspectorView([any Inspectable])` with
// `InspectedClientModel(entry)` for a selection of several entries, which
// shows one block for each entry). The name row of each block tells its
// entry (``InspectionName``), so two blocks of one type have two names. The
// host applies `.inspectorFieldLabels(.visible)` to the inspector of a tool
// call and of a terminal, and keeps the default (`.placeholder`) for the other
// entries. Each entry is an ``InspectableClientModel``: the inspector shows
// it through an ``InspectedClientModel``, whose id is the readable object id
// of the entry, such as `tool-call-call_1`
// (``InspectableClientModel/inspectorObjectID``).
//
// Each inspection is a card of short facts in groups, as a Mac inspector
// shows them: a row shows only a value that the entry has, and the text of
// a message, the input and the output of a tool call show in EditorKit's
// preview (`PreviewValue`): Markdown, code, text or a diff
// (``InspectionPreview``). The last row of each inspection is the ACP id of
// the entry, in a group with no header (``InspectionLabel/acpID``), as
// monospaced code, so it does not look like a main fact. No row is a
// read-only switch.
//
// Each row is read-only: the agent owns each entry. Each get block reads the
// entry when the row draws, so an update of the agent redraws the row. The
// rows use the kinds of EditorKit's inspector only; no AgentViewKit view
// goes inside an inspector. A status is EditorKit's status token
// (`EditorStatus`), which the inspector shows as a read-only `.status` row.
// The working directory of a terminal is EditorKit's path kind, and the
// locations of a tool call and the attachments of a user message are its
// paths kind, a path chip for each file (``InspectionPath``). A press on a
// chip opens its file or its folder.

extension ObservableTranscriptEntry where Self: InspectableClientModel {
  /// The group of the start and end times of the entry, as the client saw
  /// them, and the duration between them, in the styles of the time line of
  /// a transcript row.
  ///
  /// Each row is EditorKit's read-only `DisplayField`. The Started and Ended
  /// rows show the time of day of ``EntryTimingView/startStyle``, such as
  /// "6:13 AM", in the locale and the time zone of the inspector, and a dash
  /// while the entry has no such time. The Duration row shows the narrow
  /// units of ``EntryTimingView/lineDurationStyle``, such as "1m 15s", in the
  /// locale of the inspector. It shows where the transcript row shows a
  /// duration (``EntryTimingView/shownDuration(_:)``): for an entry that has
  /// ended, after at least ``EntryTimingView/shortestShownDuration`` (half a
  /// second). A shorter duration rounds to zero seconds and shows no row.
  static var timeGroup: FieldGroup<InspectedClientModel<Self>> {
    FieldGroup(InspectionLabel.time) {
      startedField(InspectionLabel.started)
      DisplayField(InspectionLabel.ended, format: EntryTimingView.startStyle) { $0.model.timing.endedAt }
      durationField
    }
  }

  /// The group of the start time of the entry and of its duration, with no
  /// end time: the times of a message, whose end is the start of the next
  /// entry. The rows are the Started and Duration rows of ``timeGroup``.
  static var startAndDurationGroup: FieldGroup<InspectedClientModel<Self>> {
    FieldGroup(InspectionLabel.time) {
      startedField(InspectionLabel.started)
      durationField
    }
  }

  /// The row of the time of day the entry started, such as the Started row
  /// of the time groups and the Sent row of a user message.
  ///
  /// - Parameter label: The label of the row, such as
  ///   ``InspectionLabel/started``.
  /// - Returns: The read-only row, in the style of
  ///   ``EntryTimingView/startStyle``.
  fileprivate static func startedField(
    _ label: FieldLabel
  ) -> DisplayField<InspectedClientModel<Self>, Date?> {
    DisplayField(label, format: EntryTimingView.startStyle) { $0.model.timing.startedAt }
  }

  /// The Duration row of the time groups, shown where the transcript row
  /// shows a duration.
  private static var durationField: DisplayField<InspectedClientModel<Self>, Duration?> {
    DisplayField(InspectionLabel.duration, format: EntryTimingView.lineDurationStyle) { entry in
      entry.model.timing.duration.map(Duration.seconds)
    }
    .visible { EntryTimingView.shownDuration($0.model.timing.duration) != nil }
  }

  /// The last group of an inspection: the ACP id of the entry, with no
  /// header. The id shows as monospaced code
  /// (``InspectionField/identifierPreview(of:)``), so it does not look like
  /// a main fact, and the user can select and copy it. The row shows only
  /// while the entry has an ACP id.
  ///
  /// - Parameter acpID: The ACP id of an entry, such as its `toolCallId`, or
  ///   `nil` while the agent gave none.
  /// - Returns: The group.
  static func identityGroup(
    _ acpID: @escaping @MainActor (Self) -> String?
  ) -> FieldGroup<InspectedClientModel<Self>> {
    FieldGroup(InspectionLabel.identity) {
      InspectionField.present(InspectionLabel.acpID) { acpID($0.model).map(InspectionField.identifierPreview) }
    }
    .header(.hidden)
  }
}

extension ToolCallEntry: InspectableClientModel {
  /// The title of a block of a tool call.
  private static var inspectionTitle: FieldLabel { FieldLabel(localized: "Tool Call", bundle: .module) }

  /// The name of the block of the call: its title, or the title of a block
  /// of a tool call when the call has no title.
  public var inspectionName: String { InspectionName.name(shownTitle, or: Self.inspectionTitle.text) }

  /// The facts of the call, its input, its output, its times and its id.
  ///
  /// The first group shows the title, the tool name, the readable name of
  /// the kind (``InspectionText/kind(_:locale:)``), the status,
  /// whether the call is a background run (``ToolCallEntry/backgroundRun``)
  /// and the locations of the call. No row repeats a value and no row is
  /// empty:
  ///
  /// - The Tool row shows only for a call with a tool name that is not its
  ///   title, so the name shows one time.
  /// - The Background row is a text, "Yes"
  ///   (``InspectionText/background(of:locale:)``), and not a read-only
  ///   switch. It shows only for a background run.
  /// - The Locations row shows a path chip for the file of each location, in
  ///   the order of the agent, with the line in the `name:line` form when
  ///   the agent gave one. It shows only for a call with a location. A press
  ///   on a chip opens its file.
  ///
  /// The Input group shows the raw input as pretty-printed JSON code. The
  /// Output group shows the changes of the call as a diff, the text of its
  /// content as text or Markdown (``InspectionPreview/content(of:)``), and
  /// the raw output as JSON code. Each of these rows shows only while the
  /// call has its value. The name of the group is the title of its raw
  /// JSON, and the label of the raw row is JSON, the form of the value, so
  /// the label does not repeat the title.
  ///
  /// The status, the kind and the tool name of a call are read-only values
  /// that are not clear without their names, so the inspector shows the
  /// name of each row, as a row of System Settings does. The host makes the
  /// `InspectorView`, so the host applies the modifier:
  ///
  /// ```swift
  /// InspectorView(toolCall)
  ///   .inspectorFieldLabels(.visible)
  /// ```
  public static var inspection: Inspection<InspectedClientModel<ToolCallEntry>> {
    .named(inspectionTitle, id: ClientInspectionID.toolCall, name: { $0.model.inspectionName }) {
      Field(InspectionLabel.title) { $0.model.shownTitle }
      InspectionField.present(FieldLabel(localized: "Tool", bundle: .module)) { toolName(of: $0.model) }
      Field(FieldLabel(localized: "Kind", bundle: .module)) { InspectionText.kind($0.model.shownKind) }
      Field(InspectionLabel.status) { EditorStatus($0.model.shownStatus) }
      InspectionField.present(FieldLabel(localized: "Background", bundle: .module)) { entry in
        InspectionText.background(of: entry.model.backgroundRun)
      }
      Field(FieldLabel(localized: "Locations", bundle: .module)) { entry in
        entry.model.locations.map(InspectionPath.location)
      }
      .visible { !$0.model.locations.isEmpty }
      .opening { $0.openPath($1) }
    } more: {
      FieldGroup(FieldLabel(localized: "Input", bundle: .module)) {
        jsonField(id: "raw-input") { $0.rawInput }
      }
      FieldGroup(FieldLabel(localized: "Output", bundle: .module)) {
        InspectionField.present(FieldLabel(localized: "Changes", bundle: .module)) { entry in
          InspectionPreview.changes(of: entry.model)
        }
        InspectionField.present(FieldLabel(localized: "Content", bundle: .module)) { entry in
          InspectionPreview.content(of: entry.model)
        }
        jsonField(id: "raw-output") { $0.rawOutput }
      }
      timeGroup
      identityGroup { $0.toolCallId.rawValue }
    }
  }

  /// The value of the Tool row of a call: its tool name, when the name is
  /// not the same as the title of the call.
  ///
  /// - Parameter call: The tool call.
  /// - Returns: The tool name, or `nil` when the call has no tool name or
  ///   its title shows the name, so the Tool row does not show.
  private static func toolName(of call: ToolCallEntry) -> String? {
    call.name.flatMap { $0 == call.shownTitle ? nil : $0 }
  }

  /// A row of a raw JSON value of the call, as pretty-printed JSON code
  /// (``InspectionPreview/json(_:)``), that shows only while the call has
  /// the value.
  ///
  /// The label of the row is JSON. The name of its group (Input or Output)
  /// is the title of the value, so the label does not repeat it. Because
  /// two groups have a JSON row, the row has the identifier `id`, and the
  /// scheme id of the row does not come from its label.
  ///
  /// - Parameters:
  ///   - id: The field part of the scheme id of the row, such as
  ///     `raw-input`. It never follows the locale.
  ///   - json: The JSON value of a call, or `nil` while the agent gave none.
  /// - Returns: The read-only preview field.
  private static func jsonField(
    id: String, _ json: @escaping @MainActor (ToolCallEntry) -> JSONValue?
  ) -> Field<InspectedClientModel<ToolCallEntry>, PreviewValue> {
    InspectionField.present(FieldLabel(localized: "JSON", bundle: .module)) { entry in
      json(entry.model).map(InspectionPreview.json)
    }
    .identifier(id)
  }
}

extension TerminalEntry: InspectableClientModel {
  /// The title of a block of a terminal.
  private static var inspectionTitle: FieldLabel { FieldLabel(localized: "Terminal", bundle: .module) }

  /// The name of the block of the terminal: its command, or the title of a
  /// block of a terminal when the terminal has no command.
  public var inspectionName: String { InspectionName.name(command, or: Self.inspectionTitle.text) }

  /// The command, the exit, the output and the working directory of the
  /// terminal, its times and its id.
  ///
  /// The command and the exit status of a terminal are read-only values
  /// that are not clear without their names, so the inspector shows the
  /// name of each row, as a row of System Settings does. The host makes the
  /// `InspectorView`, so the host applies the modifier:
  ///
  /// ```swift
  /// InspectorView(terminal)
  ///   .inspectorFieldLabels(.visible)
  /// ```
  public static var inspection: Inspection<InspectedClientModel<TerminalEntry>> {
    .named(inspectionTitle, id: ClientInspectionID.terminal, name: { $0.model.inspectionName }) {
      Field(FieldLabel(localized: "Command", bundle: .module)) { $0.model.command }
      Field(FieldLabel(localized: "Exit Status", bundle: .module)) { entry in
        entry.model.exitStatus.map { TerminalView.ExitSummary(code: $0.exitCode, signal: $0.signal).label }
      }
      Field(FieldLabel(localized: "Output", bundle: .module)) { $0.model.text }
        .multiline()
      InspectionPath.workingDirectory { $0.model.cwd }
    } more: {
      timeGroup
      identityGroup { $0.wireID?.acpID }
    }
  }
}

/// The shared inspection of the message entries: the user message, the
/// agent message, the thought and the message between two sessions.
enum MessageInspection {
  /// The inspection of a message entry: the Message group of `fields`, the
  /// groups of `more` after it, and the ACP id of the message last.
  ///
  /// The name of the block of an entry is its
  /// ``InspectableClientModel/inspectionName`` (``name(of:title:content:author:)``),
  /// so two blocks of one type have two names.
  ///
  /// - Parameters:
  ///   - id: The id of the inspection: the view part of the scheme id of each
  ///     row, such as `user-message`. It never follows the locale.
  ///   - title: The title of a block of the entry type.
  ///   - messageID: The id of the message of an entry, or `nil` while no
  ///     agent gave one.
  ///   - fields: The fields of the Message group, such as ``textField(_:)``.
  ///   - more: The groups between the Message group and the id, such as
  ///     the times.
  /// - Returns: The inspection.
  static func inspection<Entry: ObservableTranscriptEntry & InspectableClientModel>(
    id: String, title: String,
    messageID: @escaping @MainActor (Entry) -> String?,
    @FieldBuilder<InspectedClientModel<Entry>> fields: () -> [AnyField<InspectedClientModel<Entry>>],
    @InspectionBuilder<InspectedClientModel<Entry>> more: () -> [FieldGroup<InspectedClientModel<Entry>>]
  ) -> Inspection<InspectedClientModel<Entry>> {
    let built = fields()
    let rest = more()
    return Inspection(id: id, title: title, name: { $0.model.inspectionName }) {
      // A closure with a `return` takes no builder: the fields are built.
      FieldGroup(InspectionLabel.message) { return built }
      for group in rest { group }
      Entry.identityGroup(messageID)
    }
  }

  /// The name of the block of a message entry: its author and its start
  /// time, or the first words of its text
  /// (``InspectionName/message(author:startedAt:text:locale:timeZone:)``),
  /// or the title of its type for a message with no such name.
  ///
  /// - Parameters:
  ///   - entry: The message entry.
  ///   - title: The title of a block of the entry type.
  ///   - content: The content blocks of the entry.
  ///   - author: The author of the entry, or `nil` for an entry with no
  ///     author.
  /// - Returns: The name.
  static func name(
    of entry: some ObservableTranscriptEntry, title: String, content: [FoundationModelsACP.ContentBlock],
    author: String? = nil
  ) -> String {
    let name = InspectionName.message(
      author: author, startedAt: entry.timing.startedAt, text: InspectionText.text(of: content))
    return InspectionName.name(name, or: title)
  }

  /// The text row of a message entry: its text as rendered Markdown
  /// (``InspectionPreview/markdown(of:)``).
  ///
  /// - Parameter content: The content blocks of an entry.
  /// - Returns: The read-only preview field.
  static func textField<Entry: InspectableClientModel>(
    _ content: @escaping @MainActor (Entry) -> [FoundationModelsACP.ContentBlock]
  ) -> Field<InspectedClientModel<Entry>, PreviewValue> {
    Field(InspectionLabel.text) { InspectionPreview.markdown(of: content($0.model)) }
  }
}

extension UserMessageEntry: InspectableClientModel {
  /// The title of a block of a user message.
  private static var inspectionTitle: String { String(localized: "User Message", bundle: .module) }

  /// The name of the block of the message: the first words of its text, or
  /// the title of a block of a user message.
  public var inspectionName: String { MessageInspection.name(of: self, title: Self.inspectionTitle, content: content) }

  /// The source, the send state, the attachments and the text of the
  /// message, the time it was sent, and its id.
  ///
  /// The From row names the session or the agent that sent the message,
  /// from its `_meta.sah.message` object (``InspectionText/sender(of:)``),
  /// and shows only for a message with such an object. The Attachments row
  /// shows a path chip for each file that the message attaches
  /// (``InspectionPath/attachments(of:)``), and shows only for a message
  /// with a file. A press on a chip opens its file.
  public static var inspection: Inspection<InspectedClientModel<UserMessageEntry>> {
    MessageInspection.inspection(
      id: ClientInspectionID.userMessage, title: inspectionTitle,
      messageID: { $0.messageId?.rawValue }
    ) {
      InspectionField.present(FieldLabel(localized: "From", bundle: .module)) { entry in
        InspectionText.sender(of: entry.model.sahMessage)
      }
      Field(FieldLabel(localized: "Send State", bundle: .module)) { EditorStatus($0.model.sendState) }
      Field(FieldLabel(localized: "Attachments", bundle: .module)) { InspectionPath.attachments(of: $0.model.content) }
        .visible { !InspectionPath.attachments(of: $0.model.content).isEmpty }
        .opening { $0.openPath($1) }
      MessageInspection.textField { $0.content }
    } more: {
      FieldGroup(InspectionLabel.time) {
        startedField(FieldLabel(localized: "Sent", bundle: .module))
      }
    }
  }
}

extension AgentMessageEntry: InspectableClientModel {
  /// The title of a block of an agent message.
  private static var inspectionTitle: String { String(localized: "Agent Message", bundle: .module) }

  /// The name of the block of the message: the first words of its text, or
  /// the title of a block of an agent message.
  public var inspectionName: String { MessageInspection.name(of: self, title: Self.inspectionTitle, content: content) }

  /// The text of the message, the generation of its turn, its start and
  /// duration, and its id.
  ///
  /// The Generation group shows the usage of the turn that the agent puts in
  /// the `_meta` of the last message of a turn (``TurnUsage``). Each row
  /// shows only while the usage has its value, so a message with no usage
  /// shows no Generation group.
  public static var inspection: Inspection<InspectedClientModel<AgentMessageEntry>> {
    MessageInspection.inspection(
      id: ClientInspectionID.agentMessage, title: inspectionTitle,
      messageID: { $0.messageId?.rawValue }
    ) {
      MessageInspection.textField { $0.content }
    } more: {
      GenerationInspection.group { $0.meta }
      startAndDurationGroup
    }
  }
}

extension ThoughtEntry: InspectableClientModel {
  /// The title of a block of a thought.
  private static var inspectionTitle: String { String(localized: "Thought", bundle: .module) }

  /// The name of the block of the thought: the first words of its text, or
  /// the title of a block of a thought.
  public var inspectionName: String { MessageInspection.name(of: self, title: Self.inspectionTitle, content: content) }

  /// The text of the thought, its start and duration, and its id.
  public static var inspection: Inspection<InspectedClientModel<ThoughtEntry>> {
    MessageInspection.inspection(
      id: ClientInspectionID.thought, title: inspectionTitle,
      messageID: { $0.messageId?.rawValue }
    ) {
      MessageInspection.textField { $0.content }
    } more: {
      startAndDurationGroup
    }
  }
}

extension SessionMessageEntry: InspectableClientModel {
  /// The title of a block of a message between two sessions.
  private static var inspectionTitle: String { String(localized: "Session Message", bundle: .module) }

  /// The name of the block of the message: the id of the session that sent
  /// it and its start time, or the first words of its text, or the title of
  /// a block of a session message.
  public var inspectionName: String {
    MessageInspection.name(
      of: self, title: Self.inspectionTitle, content: content, author: senderSessionId?.rawValue)
  }

  /// The text of the message between two sessions, its sender and its
  /// recipient, its times, and its id.
  public static var inspection: Inspection<InspectedClientModel<SessionMessageEntry>> {
    MessageInspection.inspection(
      id: ClientInspectionID.sessionMessage, title: inspectionTitle,
      messageID: { $0.messageId.rawValue }
    ) {
      MessageInspection.textField { $0.content }
      // The sender shows its title from `_meta.sah.message` when the agent
      // gives one (D199 (f)), else its id.
      Field(FieldLabel(localized: "From Session", bundle: .module)) { model in
        let message = SessionMessageView.sender(in: model.model.meta)
        let session = message?.sender.sessionId ?? model.model.senderSessionId
        return message?.sender.title ?? session?.rawValue
      }
      Field(FieldLabel(localized: "To Session", bundle: .module)) { $0.model.recipientSessionId?.rawValue }
    } more: {
      timeGroup
    }
  }
}

extension PlanTranscriptEntry: InspectableClientModel {
  /// The title of a block of a plan.
  private static var inspectionTitle: FieldLabel { FieldLabel(localized: "Plan", bundle: .module) }

  /// The name of the block of the plan: the first words of its current step
  /// (``InspectionName/plan(_:)``), or the title of a block of a plan for a
  /// plan with no step.
  public var inspectionName: String { InspectionName.name(InspectionName.plan(entries), or: Self.inspectionTitle.text) }

  /// The progress of the plan, its steps, its times, and its id.
  ///
  /// The Progress row shows the completed steps of all the steps, such as
  /// "1 of 3" (``InspectionText/progress(of:locale:)``), for a plan with at
  /// least one step. The Steps row is a list: one row for each step, with
  /// its status, its priority and its text
  /// (``InspectionText/steps(of:locale:)``), and a dash for a plan with no
  /// step.
  public static var inspection: Inspection<InspectedClientModel<PlanTranscriptEntry>> {
    .named(inspectionTitle, id: ClientInspectionID.plan, name: { $0.model.inspectionName }) {
      Field(FieldLabel(localized: "Progress", bundle: .module)) { InspectionText.progress(of: $0.model.entries) }
        .visible { !$0.model.entries.isEmpty }
      Field(FieldLabel(localized: "Steps", bundle: .module)) { entry in InspectionText.steps(of: entry.model.entries) }
        .list()
    } more: {
      timeGroup
      identityGroup { $0.planId?.rawValue }
    }
  }
}

extension CompactionEntry: InspectableClientModel {
  /// The name of the block of the compaction: the first words of its
  /// summary, or its status while it has no summary.
  public var inspectionName: String {
    InspectionName.firstWords(of: InspectionText.text(of: summary)) ?? EditorStatus(status).summary
  }

  /// The status, the summary and the error of the compaction, its times,
  /// and its id.
  public static var inspection: Inspection<InspectedClientModel<CompactionEntry>> {
    .named(
      FieldLabel(localized: "Compaction", bundle: .module), id: ClientInspectionID.compaction,
      name: { $0.model.inspectionName }
    ) {
      Field(InspectionLabel.status) { EditorStatus($0.model.status) }
      Field(FieldLabel(localized: "Summary", bundle: .module)) { InspectionText.text(of: $0.model.summary) }
        .multiline()
      Field(FieldLabel(localized: "Error", bundle: .module)) { $0.model.error }
    } more: {
      timeGroup
      identityGroup { $0.compactionId.rawValue }
    }
  }
}

extension ErrorEntry: InspectableClientModel {
  /// The name of the block of the error: the first words of its message, or
  /// its code while it has no message.
  public var inspectionName: String { InspectionName.firstWords(of: message) ?? String(code.wireValue) }

  /// The code, the message and the data of the error, and its times. An
  /// error has no ACP id, so its inspection has no ACP ID row.
  ///
  /// The Data row shows the data of the error as pretty-printed JSON code
  /// (``InspectionPreview/data(of:)``), and shows only for an error with
  /// data.
  public static var inspection: Inspection<InspectedClientModel<ErrorEntry>> {
    .named(
      FieldLabel(localized: "Error", bundle: .module), id: ClientInspectionID.error,
      name: { $0.model.inspectionName }
    ) {
      Field(FieldLabel(localized: "Code", bundle: .module)) { $0.model.code.wireValue }
      Field(InspectionLabel.message) { $0.model.message }
        .multiline()
      InspectionField.present(FieldLabel(localized: "Data", bundle: .module)) { InspectionPreview.data(of: $0.model) }
    } more: {
      timeGroup
    }
  }
}

extension UnknownEntry: InspectableClientModel {
  /// The title of a block of an update that the client does not know.
  private static var inspectionTitle: String { String(localized: "Unknown Update", bundle: .module) }

  /// The name of the block of the update: its type, or the title of a block
  /// of an unknown update for an update with an empty type.
  public var inspectionName: String { InspectionName.name(type, or: Self.inspectionTitle) }

  /// The type of the update that the client does not know, and its times.
  /// An update that the client does not know has no ACP id, so its
  /// inspection has no ACP ID row.
  ///
  /// The name of the block of an update is its type, such as
  /// `x_board_update`, or the title for an update with an empty type.
  public static var inspection: Inspection<InspectedClientModel<UnknownEntry>> {
    Inspection(
      id: ClientInspectionID.unknownUpdate, title: inspectionTitle, name: { $0.model.inspectionName }
    ) {
      FieldGroup(FieldLabel(localized: "Update", bundle: .module)) {
        Field(FieldLabel(localized: "Type", bundle: .module)) { $0.model.type }
      }
      timeGroup
    }
  }
}
