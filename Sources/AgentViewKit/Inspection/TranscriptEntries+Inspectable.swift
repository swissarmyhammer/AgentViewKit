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
// the entry, in a group with no header (``InspectionLabel/acpID``).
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

  /// The last group of an inspection: the ACP id of the entry, as a text
  /// that the user can select and copy, with no header. The row shows only
  /// while the entry has an ACP id.
  ///
  /// - Parameter acpID: The ACP id of an entry, such as its `toolCallId`, or
  ///   `nil` while the agent gave none.
  /// - Returns: The group.
  static func identityGroup(
    _ acpID: @escaping @MainActor (Self) -> String?
  ) -> FieldGroup<InspectedClientModel<Self>> {
    FieldGroup(InspectionLabel.identity) {
      InspectionField.present(InspectionLabel.acpID) { acpID($0.model) }
        .selectable()
    }
    .header(.hidden)
  }
}

extension ToolCallEntry: InspectableClientModel {
  /// The facts of the call, its input, its output, its times and its id.
  ///
  /// The first group shows the title, the tool name, the kind, the status,
  /// whether the call is a background run (``ToolCallEntry/backgroundRun``)
  /// and the locations of the call. The Locations row shows a path chip for
  /// the file of each location, in the order of the agent, with the line in
  /// the `name:line` form when the agent gave one, and a dash for a call
  /// with no location. A press on a chip opens its file.
  ///
  /// The Input group shows the raw input as pretty-printed JSON code. The
  /// Output group shows the changes of the call as a diff, the text of its
  /// content as text or Markdown (``InspectionPreview/content(of:)``), and
  /// the raw output as JSON code. Each of these rows shows only while the
  /// call has its value.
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
    .named(
      FieldLabel(localized: "Tool Call", bundle: .module), id: ClientInspectionID.toolCall,
      name: { $0.model.shownTitle }
    ) {
      Field(InspectionLabel.title) { $0.model.shownTitle }
      Field(FieldLabel(localized: "Tool", bundle: .module)) { $0.model.name }
      Field(FieldLabel(localized: "Kind", bundle: .module)) { $0.model.shownKind.wireValue }
      Field(InspectionLabel.status) { EditorStatus($0.model.shownStatus) }
      Field(FieldLabel(localized: "Background", bundle: .module)) { $0.model.backgroundRun != nil }
      Field(FieldLabel(localized: "Locations", bundle: .module)) { entry in
        entry.model.locations.map(InspectionPath.location)
      }
      .opening { $0.openPath($1) }
    } more: {
      FieldGroup(FieldLabel(localized: "Input", bundle: .module)) {
        jsonField(FieldLabel(localized: "Raw Input", bundle: .module)) { $0.rawInput }
      }
      FieldGroup(FieldLabel(localized: "Output", bundle: .module)) {
        InspectionField.present(FieldLabel(localized: "Changes", bundle: .module)) { entry in
          InspectionPreview.changes(of: entry.model)
        }
        InspectionField.present(FieldLabel(localized: "Content", bundle: .module)) { entry in
          InspectionPreview.content(of: entry.model)
        }
        jsonField(FieldLabel(localized: "Raw Output", bundle: .module)) { $0.rawOutput }
      }
      timeGroup
      identityGroup { $0.toolCallId.rawValue }
    }
  }

  /// A row of a raw JSON value of the call, as pretty-printed JSON code
  /// (``InspectionPreview/json(_:)``), that shows only while the call has
  /// the value.
  ///
  /// - Parameters:
  ///   - label: The label of the row, such as Raw Input.
  ///   - json: The JSON value of a call, or `nil` while the agent gave none.
  /// - Returns: The read-only preview field.
  private static func jsonField(
    _ label: FieldLabel, _ json: @escaping @MainActor (ToolCallEntry) -> JSONValue?
  ) -> Field<InspectedClientModel<ToolCallEntry>, PreviewValue> {
    InspectionField.present(label) { entry in json(entry.model).map(InspectionPreview.json) }
  }
}

extension TerminalEntry: InspectableClientModel {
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
    .named(
      FieldLabel(localized: "Terminal", bundle: .module), id: ClientInspectionID.terminal,
      name: { $0.model.command }
    ) {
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
  /// The name of the block of an entry is its author and its start time,
  /// or the first words of its text (``InspectionName/message(author:startedAt:text:locale:timeZone:)``),
  /// so two blocks of one type have two names.
  ///
  /// - Parameters:
  ///   - id: The id of the inspection: the view part of the scheme id of each
  ///     row, such as `user-message`. It never follows the locale.
  ///   - title: The title of a block of the entry type.
  ///   - content: The content blocks of an entry.
  ///   - author: The author of an entry, or `nil` for an entry with no
  ///     author.
  ///   - messageID: The id of the message of an entry, or `nil` while no
  ///     agent gave one.
  ///   - fields: The fields of the Message group, such as ``textField(_:)``.
  ///   - more: The groups between the Message group and the id, such as
  ///     the times.
  /// - Returns: The inspection.
  static func inspection<Entry: ObservableTranscriptEntry & InspectableClientModel>(
    id: String, title: String, content: @escaping @MainActor (Entry) -> [FoundationModelsACP.ContentBlock],
    author: @escaping @MainActor (Entry) -> String? = { _ in nil },
    messageID: @escaping @MainActor (Entry) -> String?,
    @FieldBuilder<InspectedClientModel<Entry>> fields: () -> [AnyField<InspectedClientModel<Entry>>],
    @InspectionBuilder<InspectedClientModel<Entry>> more: () -> [FieldGroup<InspectedClientModel<Entry>>]
  ) -> Inspection<InspectedClientModel<Entry>> {
    let built = fields()
    let rest = more()
    let name = Inspection<InspectedClientModel<Entry>>.objectName(
      { entry in
        InspectionName.message(
          author: author(entry.model), startedAt: entry.model.timing.startedAt,
          text: InspectionText.text(of: content(entry.model)))
      }, title: title)
    return Inspection(id: id, title: title, name: name) {
      // A closure with a `return` takes no builder: the fields are built.
      FieldGroup(InspectionLabel.message) { return built }
      for group in rest { group }
      Entry.identityGroup(messageID)
    }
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
      id: ClientInspectionID.userMessage, title: String(localized: "User Message", bundle: .module),
      content: { $0.content },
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
  /// The text of the message, the generation of its turn, its start and
  /// duration, and its id.
  ///
  /// The Generation group shows the usage of the turn that the agent puts in
  /// the `_meta` of the last message of a turn (``TurnUsage``). Each row
  /// shows only while the usage has its value, so a message with no usage
  /// shows no Generation group.
  public static var inspection: Inspection<InspectedClientModel<AgentMessageEntry>> {
    MessageInspection.inspection(
      id: ClientInspectionID.agentMessage, title: String(localized: "Agent Message", bundle: .module),
      content: { $0.content },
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
  /// The text of the thought, its start and duration, and its id.
  public static var inspection: Inspection<InspectedClientModel<ThoughtEntry>> {
    MessageInspection.inspection(
      id: ClientInspectionID.thought, title: String(localized: "Thought", bundle: .module), content: { $0.content },
      messageID: { $0.messageId?.rawValue }
    ) {
      MessageInspection.textField { $0.content }
    } more: {
      startAndDurationGroup
    }
  }
}

extension SessionMessageEntry: InspectableClientModel {
  /// The text of the message between two sessions, its sender and its
  /// recipient, its times, and its id.
  public static var inspection: Inspection<InspectedClientModel<SessionMessageEntry>> {
    MessageInspection.inspection(
      id: ClientInspectionID.sessionMessage, title: String(localized: "Session Message", bundle: .module),
      content: { $0.content },
      author: { $0.senderSessionId?.rawValue },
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
  /// The progress of the plan, its steps, each with its status, its times,
  /// and its id.
  ///
  /// The Progress row shows the completed steps of all the steps, such as
  /// "1 of 3" (``InspectionText/progress(of:locale:)``), for a plan with at
  /// least one step. The name of the block of a plan is the first words of
  /// its current step (``InspectionName/plan(_:)``).
  public static var inspection: Inspection<InspectedClientModel<PlanTranscriptEntry>> {
    .named(
      FieldLabel(localized: "Plan", bundle: .module), id: ClientInspectionID.plan,
      name: { InspectionName.plan($0.model.entries) }
    ) {
      Field(FieldLabel(localized: "Progress", bundle: .module)) { InspectionText.progress(of: $0.model.entries) }
        .visible { !$0.model.entries.isEmpty }
      Field(FieldLabel(localized: "Steps", bundle: .module)) { entry in InspectionText.steps(of: entry.model.entries) }
        .multiline()
    } more: {
      timeGroup
      identityGroup { $0.planId?.rawValue }
    }
  }
}

extension CompactionEntry: InspectableClientModel {
  /// The status, the summary and the error of the compaction, its times,
  /// and its id.
  ///
  /// The name of the block of a compaction is the first words of its
  /// summary, or its status while it has no summary.
  public static var inspection: Inspection<InspectedClientModel<CompactionEntry>> {
    .named(
      FieldLabel(localized: "Compaction", bundle: .module), id: ClientInspectionID.compaction,
      name: { entry in
        InspectionName.firstWords(of: InspectionText.text(of: entry.model.summary))
          ?? EditorStatus(entry.model.status).summary
      }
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
  /// The code and the message of the error, and its times. An error has no
  /// ACP id, so its inspection has no ACP ID row.
  ///
  /// The name of the block of an error is the first words of its message,
  /// or its code while it has no message.
  public static var inspection: Inspection<InspectedClientModel<ErrorEntry>> {
    .named(
      FieldLabel(localized: "Error", bundle: .module), id: ClientInspectionID.error,
      name: { InspectionName.firstWords(of: $0.model.message) ?? String($0.model.code.wireValue) }
    ) {
      Field(FieldLabel(localized: "Code", bundle: .module)) { $0.model.code.wireValue }
      Field(InspectionLabel.message) { $0.model.message }
        .multiline()
    } more: {
      timeGroup
    }
  }
}

extension UnknownEntry: InspectableClientModel {
  /// The type of the update that the client does not know, and its times.
  /// An update that the client does not know has no ACP id, so its
  /// inspection has no ACP ID row.
  ///
  /// The name of the block of an update is its type, such as
  /// `x_board_update`, or the title for an update with an empty type.
  public static var inspection: Inspection<InspectedClientModel<UnknownEntry>> {
    let title = String(localized: "Unknown Update", bundle: .module)
    let name = Inspection<InspectedClientModel<UnknownEntry>>.objectName(
      { $0.model.type }, title: title)
    return Inspection(id: ClientInspectionID.unknownUpdate, title: title, name: name) {
      FieldGroup(FieldLabel(localized: "Update", bundle: .module)) {
        Field(FieldLabel(localized: "Type", bundle: .module)) { $0.model.type }
      }
      timeGroup
    }
  }
}
